;;; SRFI 69: basic hash tables. What the text leaves open:
;;;
;;; - Keys, values and associations come in the order of insertion, so what a program prints never depends on addresses.
;;; - Procedures that walk through a table may delete associations and change values. Whether they
;;;   see those that they add is not specified.
;;; - The hash function of a user gets one argument, the key, and returns an exact integer. For eq?, eqv?, equal?,
;;;   string=?, string-ci=? and = there is one already, which is better than what can be written: it knows addresses.
;;;   Called directly, `hash' and `hash-by-identity' give all records of a program the same number.
;;; - A key that is changed while it is in a table may not be found again; what else is there is still found.
;;;
;;; `entries' is [key0 value0 code0 key1 value1 code1 ...] in the order of insertion, with -1 as the
;;; code of a key that was deleted. `index' is an open addressing table of fixnums that contain
;;;
;;;     the hash code of a key, 31 bits | its place in entries, 29 bits         or -1: free
;;;
;;; So keys are only compared if they have the same code, and to make a larger index
;;; no key has to be looked at. This layout is that of Python's dictionaries (Raymond Hettinger's idea), as in
;;; lib/hash.scm; the hash codes are Fibonacci hashing (Knuth, The Art of Computer Programming, volume 3, 6.4).
;;;
;;; **Addresses.** Some objects have nothing to hash but their address, and each garbage collection
;;; moves them all. Bit 0 of a hash code says that it depends on an address. The last element
;;; of the index is the number of collections, (%gc-count), when all such keys had their places,
;;; or #f if there are none. If there has been a collection since, or there is one during the search,
;;; whoever looks for such a key goes through all entries, and makes a new index for the next
;;; one. So this ends, however many collections there are. If a key is found by its address alone, so that same means eq?,
;;; its code in `entries' is 1, and low-level procedures of lib/r7rs/data.scm do all that: these take no time in the sense of
;;; `tower replay' (docs/REPLAY.md), as how long a search takes is different in each run. Gambit's tables (Marc Feeley and others; lib/mem.c) also
;;; get their order back at the first use after a collection.
;;;
;;; **Threads.** Several can look things up in a table at once: a new index takes the place of
;;; the old one in one step when it is complete, and the entries stay where they are. Who changes a
;;; table must be alone with it, as with other data: use a mutex. Without one an answer may be
;;; wrong, but every search ends, after one round at the latest.
;;;
;;; On one processor, look-ups, changes and growing are under (declare (not interrupts-enabled)): no other thread of it gets in, as far
;;; as no procedure of the program is called (its own hash function or equivalence, `equal?' of keys that are not eq?). Gerbil's
;;; library counts on this, as with Gambit's tables. What `hash-table-update!' and the walks do with procedures of the program is not.

(define-library (srfi 69)
  (export make-hash-table hash-table? alist->hash-table hash-table-equivalence-function hash-table-hash-function
          hash-table-ref hash-table-ref/default hash-table-set! hash-table-delete! hash-table-exists? hash-table-update!
          hash-table-update!/default hash-table-size hash-table-keys hash-table-values hash-table-walk hash-table-fold
          hash-table->alist hash-table-copy hash-table-merge!
          hash string-hash string-ci-hash hash-by-identity)
  (import (scheme base) (scheme char) (scheme cxr) (only (tower declare) declare)
          (rename (only (tower core) %hash %mix %text=? %same-texts %hash-text %hash-words %type:text text-chars string-hash symbol-hash %gc-count
                        %address-find %address-scan %address-fill!
                        fixnum? flonum? bignum? ratio? %complex? %complex-real %complex-imaginary
                        %fx< %fx>= %fxand %fxor %fxxor %wrap+ %wrap- %wrap* %shift-left %shift-right)
                  (string-hash bytes-hash)))
  (begin

    ;; ---- Codes: even numbers, or odd ones if they depend on an address

    ;; Bits 1 to 30 are the code; the index uses the lowest of them. First the high bits of n come down, then those
    ;; of the product. Without either, regular keys such as multiples of 16 or of 2^30 need up to 100 steps for a
    ;; search and not 1.5: found by trying 16 families of keys.
    (define (code n)
      (let ((n (%shift-right (%wrap* (%fxxor n (%shift-right n 32)) 880753656798294137) 30)))
        (%fxand (%fxxor n (%shift-right n 12)) 2147483646)))
    ;; An address is a fixnum when its tag has been cleared (docs/VALUES.md, rule 2).
    ;; Not 1, which is for keys that are nothing but an address.
    (define-syntax address-code (syntax-rules () ((_ x) (%fxor (code (%fxand x -1)) 1))))
    (define (odd-code c) (if (eq? c 0) 3 (%fxor c 1)))
    ;; Of a fixnum or symbol. That of a symbol is not that of the string.
    (define (word-code x) (code (if (fixnum? x) x (%fxxor (symbol-hash x) 1))))

    (define (eq-code x)
      (declare (not interrupts-enabled))
      (cond ((pair? x) 1)
            ((or (fixnum? x) (symbol? x)) (word-code x))
            ((char? x) (code (- -1 (char->integer x))))
            ((or (flonum? x) (null? x) (boolean? x)) (code (%hash x)))
            (else 1)))
    ;; Another kind of number that eqv? compares by value must be added here.
    (define (eqv-code x)
      (declare (not interrupts-enabled))
      (cond ((or (bignum? x) (ratio? x)) (code (%hash x)))
            ((%complex? x) (code-of-parts (eqv-code (%complex-real x)) (eqv-code (%complex-imaginary x))))
            (else (eq-code x))))
    (define (code-of-parts a b) (code (%wrap+ (%wrap* a 31) b)))

    ;; For equal?. Keys may be circular, or large: only their first 255 nodes count. Fewer would be faster for
    ;; keys that differ at once, but those that do not all have the same code. A position in a game is a
    ;; list of 100 nodes, and to find it, equal? has to look at all of them anyway.
    (define (equal-code x)
      (declare (not interrupts-enabled))
      (cond ((or (pair? x) (vector? x))
             (let ((s (hash-nodes 255 x)))
               (if (eq? (%fxand s 256) 0) (code (%shift-right s 10)) (odd-code (code (%shift-right s 10))))))
            ((string? x) (string-code x))
            ((bytevector? x) (code (+ 1 (bytes-hash x))))
            (else (eqv-code x))))

    ;; s is a fixnum: bits 0-7, how many nodes we may still look at; bit 8, whether an address has been used;
    ;; bit 9, that none may be; the others, a hash code of what we have seen.
    (define (hash-nodes s x)
      (declare (not interrupts-enabled))
      (cond ((eq? (%fxand s 255) 0) s)
            ((pair? x)
             (let ((s (blend (%wrap- s 1) 17)) (a (car x)))
               (hash-nodes (if (or (fixnum? a) (symbol? a)) (hash-word s a) (hash-part s a)) (cdr x))))
            ((vector? x)
             (let ((n (vector-length x)))
               (let loop ((i 0) (s (blend (%wrap- s 1) (+ n 100))))
                 (cond ((= i n) s)
                       ((eq? (%fxand s 255) 0) s)
                       ((and (= i 128) (> n 255)) (loop (- n 100) s))               ; also the end of a long one
                       (else (loop (+ i 1) (hash-part s (vector-ref x i))))))))
            ((or (fixnum? x) (symbol? x)) (hash-word s x))
            (else
             (let ((h (equal-code x)) (s (%wrap- s 1)))
               (cond ((eq? (%fxand h 1) 0) (blend s h))
                     ((eq? (%fxand s 512) 0) (blend (%fxor s 256) (if (eq? h 1) (address-code x) h)))
                     (else (blend s 7)))))))
    (define (hash-word s x)
      (if (eq? (%fxand s 255) 0) s (blend (%wrap- s 1) (if (fixnum? x) x (symbol-hash x)))))
    ;; One eighth of the nodes left is kept for what comes after x.
    (define (hash-part s x)
      (let ((kept (%shift-right (%fxand s 255) 3)))
        (%wrap+ (hash-nodes (%wrap- s kept) x) kept)))
    (define (blend s h)
      (%fxor (%shift-left (%shift-right (%wrap* (%wrap+ (%wrap* (%shift-right s 10) 31) h) 880753656798294137) 30) 10)
             (%fxand s 1023)))

    ;; The same for the same characters, however they are stored: lib/r7rs/strings.scm.
    (define (text-hash s) (or (%hash-text s %type:text) (wide-hash s)))
    (define (wide-hash s)
      (declare (not interrupts-enabled))
      (let ((chars (text-chars s)))
        (if (bytevector? chars)
            (%hash-words chars)
            (let* ((n (vector-length chars)) (bytes (make-bytevector n 0)))
              (let loop ((i 0) (h n) (wide? #f))
                (if (= i n)
                    (if wide? h (%hash-words bytes))
                    (let ((c (char->integer (vector-ref chars i))))
                      (if (< c 256) (bytevector-u8-set! bytes i c))
                      (loop (+ i 1) (%mix (%wrap+ (%wrap* h 31) c)) (or wide? (>= c 256))))))))))
    (define (string-code s)
      (declare (not interrupts-enabled))
      (code (text-hash s)))
    (define (string-ci-code s)
      (declare (not interrupts-enabled))
      (string-code (string-foldcase s)))
    ;; Numbers that are = have the same value as inexact numbers, but for the two zeros.
    (define (number-code x)
      (declare (not interrupts-enabled))
      (cond ((not (%complex? x)) (code (%hash (+ (inexact x) 0.0))))
            ((zero? (%complex-imaginary x)) (number-code (%complex-real x)))         ; an inexact 0
            (else (code-of-parts (number-code (%complex-real x)) (number-code (%complex-imaginary x))))))

    ;; ---- Hash functions

    ;; For everybody: not negative, and it stays the same when objects move. Of an object that has nothing to hash
    ;; but its address, it only says that there is one.
    (define (stable-hash x)
      (declare (not interrupts-enabled))
      (if (or (pair? x) (vector? x))
          (%shift-right (code (%shift-right (hash-nodes 767 x) 10)) 1)
          (let ((h (equal-code x))) (if (eq? (%fxand h 1) 0) (%shift-right h 1) 7))))
    (define (within h bound) (if (null? bound) h (modulo h (car bound))))
    (define (hash x . bound)
      (declare (not interrupts-enabled))
      (within (stable-hash x) bound))
    (define (hash-by-identity x . bound)
      (declare (not interrupts-enabled))
      (within (if (or (pair? x) (vector? x) (string? x) (bytevector? x)) 7 (stable-hash x)) bound))
    (define (string-hash s . bound) (within (quotient (string-code s) 2) bound))
    (define (string-ci-hash s . bound) (within (quotient (string-ci-code s) 2) bound))

    ;; For equivalences that we know: our code, #f for eq?; the same for two arguments; and what
    ;; `hash-table-hash-function' returns.
    (define known
      (list (list eq? #f #f hash-by-identity)
            (list eqv? eqv-code eqv? hash)
            (list equal? equal-code equal? hash)
            (list string=? string-code %text=? string-hash)
            (list string-ci=? string-ci-code string-ci=? string-ci-hash)
            (list = number-code = (lambda (x) (quotient (number-code x) 2)))))

    (define (code-function f)
      (lambda (key)
        (declare (not interrupts-enabled))
        (let ((h (f key)))
          (if (not (exact-integer? h)) (error "the hash function of a table did not return an exact integer:" h key))
          (code (%hash h)))))

    ;; ---- Tables

    (define-record-type table
      (make-table index entries used holes hash same? equivalence function) hash-table?
      (index index-of set-index!)
      (entries entries-of set-entries!)
      (used used-of set-used!)              ; first free place in entries
      (holes holes-of set-holes!)           ; how many keys there have been replaced by `hole': they were deleted
      (hash hash-of)                        ; key -> its code; #f: eq-code
      (same? same-of)                       ; the equivalence of the keys; #f: eq?
      (equivalence hash-table-equivalence-function) (function hash-table-hash-function))        ; what the program gave us
    (define hole (list 'deleted))

    ;; Half of the index is free: there is room for size / 2 keys.
    (define (new-index size)
      (declare (not interrupts-enabled))
      (let ((index (make-vector (+ size 1) -1))) (vector-set! index size #f) index))
    (define (new-entries size)
      (declare (not interrupts-enabled))
      (make-vector (* 3 (quotient size 2)) #f))

    (define (make-hash-table . options)
      (let* ((same? (if (pair? options) (car options) equal?))
             (f (if (and (pair? options) (pair? (cdr options))) (cadr options) #f))
             (k (or (assq same? known) (list same? equal-code same? hash)))
             (function (cadddr k)))
        (if (or (not f) (eq? f function))
            (make-table (new-index 8) (new-entries 8) 0 0 (cadr k) (caddr k) same? function)
            (make-table (new-index 8) (new-entries 8) 0 0 (code-function f) (caddr k) same? f))))
    (define (hash-table-copy t)
      (make-table (vector-copy (index-of t)) (vector-copy (entries-of t)) (used-of t) (holes-of t) (hash-of t) (same-of t)
                  (hash-table-equivalence-function t) (hash-table-hash-function t)))
    (define (hash-table-size t) (- (quotient (used-of t) 3) (holes-of t)))

    (define (alist->hash-table l . options)
      (let ((t (apply make-hash-table options)))
        (for-each (lambda (p) (if (not (hash-table-exists? t (car p))) (hash-table-set! t (car p) (cdr p)))) l)
        t))

    ;; ---- Search

    (define (word-place w) (%fxand w 536870911))
    (define (index-start h index) (%fxand (%shift-right h 1) (%wrap- (vector-length index) 2)))
    (define (index-next i index) (%fxand (%wrap+ i 1) (%wrap- (vector-length index) 2)))
    (define (collections index) (vector-ref index (%wrap- (vector-length index) 1)))

    ;; These are what each search does; so they are syntax, where procedures would do.
    (define-syntax code-of
      (syntax-rules ()
        ((_ t k)
         (let ((hash (hash-of t)))
           (cond ((and (or (fixnum? k) (symbol? k)) (or (not hash) (eq? hash eqv-code) (eq? hash equal-code))) (word-code k))
                 ((and (or (eq? hash string-code) (eq? hash equal-code)) (%hash-text k %type:text)) => code)
                 (hash (hash k))
                 (else (eq-code k)))))))
    (define-syntax same-key?
      (syntax-rules ()
        ((_ t key k)
         (or (eq? key k)
             (let* ((same? (same-of t))
                    ;; Do we know that two strings are the same key if they have the same characters, and only then?
                    (same (if (or (eq? same? %text=?) (eq? same? equal?)) (%same-texts key k %type:text) 0)))
               (if (eq? same 0) (and same? (not (eq? key hole)) (same? key k)) same))))))
    ;; The place of the key k, of code h, among the entries, or a negative number.
    (define-syntax search
      (syntax-rules ()
        ((_ index t k h)
         (let ((entries (entries-of t)) (start (index-start h index)))
           (let loop ((i start))
             (let ((w (vector-ref index i)))
               (cond ((and (eq? (%shift-right w 29) h) (let ((key (vector-ref entries (word-place w)))) (same-key? t key k)))
                      (word-place w))
                     ((%fx< w 0) -1)
                     (else (let ((i (index-next i index))) (if (eq? i start) -1 (loop i)))))))))))
    (define-syntax find
      (syntax-rules ()
        ((_ t k h)
         (cond ((eq? (%fxand h 1) 0) (let ((index (index-of t))) (search index t k h)))
               ((eq? h 1) (find-address t k))
               (else (find-moving t k h))))))
    (define (place t key)
      (declare (not interrupts-enabled))
      (let ((h (code-of t key))) (find t key h)))

    ;; As many steps wherever things are, and whenever they move.
    (define (find-address t k)
      (declare (not interrupts-enabled))
      (let ((mark (collections (index-of t))))
        (if (and mark (not (eq? mark (%gc-count)))) (renew-index! t)))
      (let* ((index (index-of t)) (at (%address-find index (entries-of t) k)))
        (if (or (%fx>= at 0) (not (collections index)) (eq? (collections index) (%gc-count)))
            at
            (%address-scan (entries-of t) (used-of t) k))))     ; another processor has just made a collection
    (define (renew-index! t)
      (declare (not interrupts-enabled))
      (set-index! t (make-index (hash-of t) (entries-of t) (used-of t) (- (vector-length (index-of t)) 1))))

    ;; A key with an address somewhere inside
    (define (find-moving t k h)
      (declare (not interrupts-enabled))
      (let ((index (index-of t)))
        (cond ((not (collections index)) -1)
              ((eq? (collections index) (%gc-count))
               (let ((at (search index t k h)))
                 (cond ((%fx>= at 0) at)
                       ;; Not there, if h and the index are from after the last collection.
                       ((and (eq? h ((hash-of t) k)) (eq? (collections index) (%gc-count))) -1)
                       (else (find-moved t k)))))
              (else (find-moved t k)))))
    ;; Make a new index for the next search. This one looks through the entries, which is right whatever moves.
    (define (find-moved t k)
      (declare (not interrupts-enabled))
      (let ((entries (entries-of t)) (used (used-of t)) (index (index-of t)))
        (if (not (eq? (collections index) (%gc-count))) (renew-index! t))
        (let loop ((at 0))
          (cond ((>= at used) -1)
                ((let ((key (vector-ref entries at))) (same-key? t key k)) at)
                (else (loop (+ at 3)))))))

    ;; ---- Changes

    ;; Half of the index is free, so there is a place. But threads that add without a mutex can fill all of it: then after one round
    ;; we give up, as every search does.
    (define-syntax place!
      (syntax-rules ()
        ((_ index code at)
         (let ((h code))
           (let ((start (index-start h index)))
             (let loop ((i start))
               (if (%fx< (vector-ref index i) 0)
                   (vector-set! index i (%fxor (%shift-left h 29) at))
                   (let ((i (index-next i index))) (if (not (eq? i start)) (loop i))))))))))

    (define (make-index hash entries used size)
      (declare (not interrupts-enabled))
      (let* ((index (new-index size)) (collections (%gc-count)) (kinds (%address-fill! index entries 0 used)))
        (if (not (eq? kinds 0)) (vector-set! index size collections))   ; counted before we looked at any address
        (if (%fx< 1 kinds)
            (let next ((at 0))
              (if (%fx< at used)
                  (let ((h (vector-ref entries (%wrap+ at 2))))
                    (if (and (%fx< 1 h) (eq? (%fxand h 1) 1)) (place! index (hash (vector-ref entries at)) at))
                    (next (%wrap+ at 3))))))
        index))

    ;; The entries are full: leave out the holes, and take a size of which at most half is used then.
    (define (make-room! t)
      (declare (not interrupts-enabled))
      (let* ((old (entries-of t)) (used (used-of t)) (needed (* 4 (hash-table-size t)))
             (size (let fit ((size 8)) (if (> needed size) (fit (* 2 size)) size)))
             (entries (new-entries size)))
        (if (> size 268435456) (error "too many keys in a table"))
        (let loop ((from 0) (to 0))
          (cond ((>= from used)
                 (set-index! t (make-index (hash-of t) entries to size))
                 (set-entries! t entries)
                 (set-used! t to)
                 (set-holes! t 0))
                ((%fx< (vector-ref old (%wrap+ from 2)) 0) (loop (%wrap+ from 3) to))
                (else
                 (vector-set! entries to (vector-ref old from))
                 (vector-set! entries (%wrap+ to 1) (vector-ref old (%wrap+ from 1)))
                 (vector-set! entries (%wrap+ to 2) (vector-ref old (%wrap+ from 2)))
                 (loop (%wrap+ from 3) (%wrap+ to 3)))))))

    ;; Add a key known to be absent.
    (define (add! t k h v)
      (declare (not interrupts-enabled))
      (if (>= (used-of t) (vector-length (entries-of t))) (make-room! t))
      (let ((at (used-of t)) (entries (entries-of t)) (index (index-of t)))
        (vector-set! entries at k)
        (vector-set! entries (%wrap+ at 1) v)
        (vector-set! entries (%wrap+ at 2) h)
        (if (eq? (%fxand h 1) 0)
            (place! index h at)
            ;; Its address may have changed since h was computed. If the others have moved too, the index is
            ;; no longer good for any of them: no number of collections is -1.
            (let ((now (%gc-count)))
              (if (eq? h 1) (%address-fill! index entries at (%wrap+ at 3)) (place! index ((hash-of t) k) at))
              (if (not (eq? (collections index) now))
                  (vector-set! index (- (vector-length index) 1) (if (collections index) -1 now)))))
        (set-used! t (%wrap+ at 3))))

    ;; ---- One association

    (define (value-at t at) (vector-ref (entries-of t) (%wrap+ at 1)))
    (define (hash-table-ref t key . thunk)
      (declare (not interrupts-enabled))
      (let ((at (place t key)))
        (cond ((>= at 0) (value-at t at))
              ((pair? thunk) ((car thunk)))
              (else (error "hash-table-ref: there is no such key:" key)))))
    (define (hash-table-ref/default t key default)
      (declare (not interrupts-enabled))
      (let* ((h (code-of t key)) (at (find t key h)))
        (if (%fx< at 0) default (value-at t at))))
    (define (hash-table-exists? t key)
      (declare (not interrupts-enabled))
      (>= (place t key) 0))
    (define (hash-table-set! t key value)
      (declare (not interrupts-enabled))
      (let* ((h (code-of t key)) (at (find t key h)))
        (if (%fx< at 0)
            (add! t key h value)
            (vector-set! (entries-of t) (%wrap+ at 1) value))))
    ;; The index still leads to the hole, so that a search goes on behind it.
    (define (hash-table-delete! t key)
      (declare (not interrupts-enabled))
      (let ((at (place t key)) (entries (entries-of t)))
        (when (%fx>= at 0)
          (vector-set! entries at hole)
          (vector-set! entries (%wrap+ at 1) #f)
          (vector-set! entries (%wrap+ at 2) -1)
          (set-holes! t (+ (holes-of t) 1)))))

    ;; Search once, unless f or the thunk have changed the table.
    (define (hash-table-update! t key f . thunk)
      (let ((at (place t key)) (entries (entries-of t)) (used (used-of t)))
        (define (same-place?) (and (eq? entries (entries-of t)) (= used (used-of t))))
        (if (>= at 0)
            (let* ((found (vector-ref entries at)) (value (f (value-at t at))))
              (if (and (same-place?) (eq? found (vector-ref entries at)))
                  (vector-set! entries (+ at 1) value)
                  (hash-table-set! t key value)))
            (let ((value (f (if (pair? thunk) ((car thunk)) (error "hash-table-update!: there is no such key:" key)))))
              (if (same-place?)
                  (add! t key (code-of t key) value)
                  (hash-table-set! t key value))))))
    (define (hash-table-update!/default t key f default)
      (hash-table-update! t key f (lambda () default)))

    ;; ---- All associations

    (define (hash-table-fold t f acc)
      (let ((entries (entries-of t)) (used (used-of t)))
        (let loop ((at 0) (acc acc))
          (cond ((>= at used) acc)
                ((eq? (vector-ref entries at) hole) (loop (+ at 3) acc))
                (else (loop (+ at 3) (f (vector-ref entries at) (vector-ref entries (+ at 1)) acc)))))))
    ;; The same from the last to the first: handy to build lists.
    (define (collect t f)
      (let ((entries (entries-of t)))
        (let loop ((at (- (used-of t) 3)) (l '()))
          (cond ((< at 0) l)
                ((eq? (vector-ref entries at) hole) (loop (- at 3) l))
                (else (loop (- at 3) (cons (f (vector-ref entries at) (vector-ref entries (+ at 1))) l)))))))
    (define (hash-table-walk t f) (hash-table-fold t (lambda (key value acc) (f key value) acc) #f))
    (define (hash-table-keys t) (collect t (lambda (k v) k)))
    (define (hash-table-values t) (collect t (lambda (k v) v)))
    (define (hash-table->alist t) (collect t (lambda (k v) (cons k v))))
    (define (hash-table-merge! t from)
      (hash-table-walk from (lambda (key value) (hash-table-set! t key value)))
      t)))
