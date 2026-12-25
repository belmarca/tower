;;; tables.scm -- hash codes of any object, and hash tables with any objects as keys.
;;;
;;; The tables with eq? serve equal? and write, for circular data, and the front end. Those
;;; with other equivalences are for (srfi 69): lib/srfi/69.sld.
;;;
;;; `entries' is [key0 value0 code0 key1 value1 code1 ...] in the order of insertion, so
;;; what a program prints of a table never depends on addresses. `index' is an open addressing
;;; table of fixnums that contain
;;;
;;;     the hash code of a key, 31 bits | its place in entries, 29 bits         or -1: free
;;;
;;; So keys are only compared if they have the same code, and to make a larger index
;;; no key has to be looked at.
;;;
;;; **Addresses.** Some objects have nothing to hash but their address, and the garbage collector
;;; moves them. Bit 0 of a hash code says that it depends on an address. The last element
;;; of the index is the number of collections, (%gc-count), when all such keys had their places,
;;; or #f if there are none. If there has been a collection since, whoever looks for such a
;;; key makes a new index first. If there is one while we search, we may miss the key; then,
;;; which is rare, we look through all entries. So this ends, however many collections there are.
;;;
;;; **Threads.** Several can look things up in a table at once: a new index takes the place of
;;; the old one in one step when it is complete, and the entries stay where they are. Who changes a
;;; table must be alone with it, as with other data: use a mutex. Without one an answer may be
;;; wrong, but every search ends, after one round at the latest.

(define-record dictionary
  index entries
  used                                  ; first free place in entries
  holes                                 ; how many keys there have been replaced by %hole: they were deleted
  hash                                  ; key -> its code, even, or odd if that depends on an address
  same?                                 ; the equivalence of the keys
  words?                                ; is `hash' that of eq? for fixnums and symbols? Then we do not call it for them
  note)                                 ; for those who build on this

(define %hole '(deleted))

;; Half of the index is free: there is room for size / 2 keys.
(define (%new-index size) (let ((index (make-vector (+ size 1) -1))) (vector-set! index size #f) index))
(define (%new-entries size) (make-vector (* 3 (quotient size 2)) #f))
(define (make-dictionary-for hash same? words? note)
  (make-dictionary (%new-index 8) (%new-entries 8) 0 0 hash same? words? note))
(define (dictionary-count t) (- (quotient (dictionary-used t) 3) (dictionary-holes t)))

;;; ---------------------------------------------------------------- Hash codes

;; Bits 1 to 30 are the code; the index uses the lowest of them. First the high bits of n come down, then those of
;; the product. Without either, regular keys such as multiples of 16 or of 2^30 need up to 100 steps for a search
;; and not 1.5: found by trying 16 families of keys.
(define (%code n)
  (let ((n (%shift-right (%wrap* (%fxxor n (%shift-right n 32)) 880753656798294137) 30)))
    (%fxand (%fxxor n (%shift-right n 12)) 2147483646)))

;; Of a fixnum or symbol. That of a symbol is not that of the string.
(define-macro (%word-hash x) `(%code (if (fixnum? ,x) ,x (%fxxor (symbol-hash ,x) 1))))
(define-macro (%simple? x) `(if (fixnum? ,x) #t (symbol? ,x)))

;; For eq?. An address is a fixnum when its tag has been cleared (docs/VALUES.md, rule 2).
(define (%eq-hash x)
  (cond ((%simple? x) (%word-hash x))
        ((char? x) (%code (- -1 (char->integer x))))
        ((if (flonum? x) #t (if (null? x) #t (boolean? x))) (%code (%hash x)))
        (else (%fxor (%code (%fxand x -1)) 1))))

;; Another kind of number that eqv? compares by value must be added here.
(define (%eqv-hash x)
  (if (if (bignum? x) #t (ratio? x)) (%code (%hash x)) (%eq-hash x)))

;; For equal?. Keys may be circular, or large: only their first 255 nodes count. Fewer would be faster for
;; keys that differ at once, but those that do not all have the same code. A position in a game is a
;; list of 100 nodes, and to find it, equal? has to look at all of them anyway.
(define (%equal-hash x)
  (cond ((if (pair? x) #t (vector? x))
         (let ((s (%hash-nodes 255 x)))
           (%fxor (%code (%shift-right s 10)) (%fxand (%shift-right s 8) 1))))
        ((text? x) (%code (%text-hash x)))
        ((string? x) (%code (+ 1 (string-hash x))))
        (else (%eqv-hash x))))

;; s is a fixnum: bits 0-7, how many nodes we may still look at; bit 8, whether an address has been used;
;; bit 9, that none may be; the others, a hash code of what we have seen.
(define (%hash-nodes s x)
  (cond ((eq? (%fxand s 255) 0) s)
        ((pair? x)
         (let ((s (%blend (%wrap- s 1) 17)) (a (car x)))
           (%hash-nodes (if (%simple? a) (%hash-word s a) (%hash-part s a)) (cdr x))))
        ((vector? x)
         (let ((n (vector-length x)))
           (let loop ((i 0) (s (%blend (%wrap- s 1) (+ n 100))))
             (cond ((= i n) s)
                   ((eq? (%fxand s 255) 0) s)
                   ((if (= i 128) (> n 255) #f) (loop (- n 100) s))             ; also the end of a long one
                   (else (loop (+ i 1) (%hash-part s (vector-ref x i))))))))
        ((%simple? x) (%hash-word s x))
        (else
         (let ((h (%equal-hash x)) (s (%wrap- s 1)))
           (cond ((eq? (%fxand h 1) 0) (%blend s h))
                 ((eq? (%fxand s 512) 0) (%blend (%fxor s 256) h))
                 (else (%blend s 7)))))))
(define (%hash-word s x)
  (if (eq? (%fxand s 255) 0) s (%blend (%wrap- s 1) (if (fixnum? x) x (symbol-hash x)))))
;; One eighth of the nodes left is kept for what comes after x.
(define (%hash-part s x)
  (let ((kept (%shift-right (%fxand s 255) 3)))
    (%wrap+ (%hash-nodes (%wrap- s kept) x) kept)))
(define (%blend s h)
  (%fxor (%shift-left (%shift-right (%wrap* (%wrap+ (%wrap* (%shift-right s 10) 31) h) 880753656798294137) 30) 10)
         (%fxand s 1023)))

;; The same for the same characters, however they are stored (strings.scm).
(define (%text-hash t)
  (let ((chars (text-chars t)))
    (if (string? chars)
        (string-hash chars)
        (let* ((n (vector-length chars)) (bytes (make-string n 0)))
          (let loop ((i 0) (h n) (wide? #f))
            (if (= i n)
                (if wide? h (string-hash bytes))
                (let ((c (char->integer (vector-ref chars i))))
                  (if (< c 256) (byte-set! bytes i c))
                  (loop (+ i 1) (%mix (wrap+ (wrap* h 31) c)) (if wide? #t (>= c 256))))))))))

;; For everybody: not negative, and it stays the same when objects move. Of an object that has nothing to hash
;; but its address, it only says that there is one.
(define (%stable-hash x)
  (if (if (pair? x) #t (vector? x))
      (%shift-right (%code (%shift-right (%hash-nodes 767 x) 10)) 1)
      (let ((h (%equal-hash x))) (if (eq? (%fxand h 1) 0) (%shift-right h 1) 7))))

;;; ---------------------------------------------------------------- Search

(define (%word-place w) (%fxand w 536870911))
(define (%word-code w) (%shift-right w 29))
(define (%make-word h at) (%fxor (%shift-left h 29) at))
(define (%index-mask index) (%wrap- (vector-length index) 2))
(define (%index-start h mask) (%fxand (%shift-right h 1) mask))

;; These two are what each search does; so they are written with macros, where other procedures would do.
(define-macro (%code-of t k)
  `(if (if (%simple? ,k) (dictionary-words? ,t) #f) (%word-hash ,k) ((dictionary-hash ,t) ,k)))
(define (dictionary-code t k) (%code-of t k))

;; The place in the entries of t of the key k, of code h, or a negative number.
(define-macro (%search index t k h)
  `(let* ((entries (dictionary-entries ,t)) (mask (%index-mask ,index)) (start (%index-start ,h mask)))
     (let loop ((i start))
       (let ((w (vector-ref ,index i)))
         (if (if (eq? (%word-code w) ,h)
                 (let ((key (vector-ref entries (%word-place w))))
                   (if (eq? key ,k) #t (if (eq? key %hole) #f ((dictionary-same? ,t) key ,k))))
                 #f)
             (%word-place w)
             (if (%fx< w 0)
                 -1
                 (let ((i (%fxand (%wrap+ i 1) mask))) (if (eq? i start) -1 (loop i)))))))))
(define (dictionary-find t k h)
  (if (eq? (%fxand h 1) 0)
      (let ((index (dictionary-index t))) (%search index t k h))
      (%find-moving t k h)))

(define (%collections index) (vector-ref index (- (vector-length index) 1)))
(define (%find-moving t k h)
  (let ((index (dictionary-index t)))
    (cond ((not (%collections index)) -1)
          ((eq? (%collections index) (%gc-count))
           (let ((at (%search index t k h)))
             (cond ((>= at 0) at)
                   ;; Not there, if h and the index are from after the last collection.
                   ((if (eq? h ((dictionary-hash t) k)) (eq? (%collections index) (%gc-count)) #f) -1)
                   (else (%find-moved t k)))))
          (else (%find-moved t k)))))
(define (%find-moved t k)
  (let* ((index (%current-index t)) (h ((dictionary-hash t) k)) (at (%search index t k h)))
    (if (if (>= at 0) #t (eq? (%collections index) (%gc-count)))
        at
        (let loop ((at (- (dictionary-used t) 3)))          ; objects have moved in the meantime
          (cond ((< at 0) -1)
                ((let ((key (vector-ref (dictionary-entries t) at)))
                   (if (eq? key k) #t (if (eq? key %hole) #f ((dictionary-same? t) key k))))
                 at)
                (else (loop (- at 3))))))))

(define (%current-index t)
  (let ((index (dictionary-index t)))
    (if (eq? (%collections index) (%gc-count))
        index
        (let ((new (%index-of (dictionary-entries t) (dictionary-used t) (- (vector-length index) 1) (dictionary-hash t))))
          (set-dictionary-index! t new)
          new))))

;;; ---------------------------------------------------------------- Changes

(define (%place! index h at)
  (let* ((mask (%index-mask index)) (start (%index-start h mask)))
    (let loop ((i start))
      (if (%fx< (vector-ref index i) 0)
          (vector-set! index i (%make-word h at))
          (let ((i (%fxand (%wrap+ i 1) mask))) (if (not (eq? i start)) (loop i)))))))

(define (%index-of entries used size hash)
  (let ((index (%new-index size)) (collections (%gc-count)))    ; before we look at any address
    (let loop ((at 0))
      (cond ((>= at used) index)
            ((eq? (vector-ref entries at) %hole) (loop (+ at 3)))
            (else
             (let ((h (vector-ref entries (+ at 2))))
               (if (eq? (%fxand h 1) 0)
                   (%place! index h at)
                   (begin (vector-set! index size collections)
                          (%place! index (hash (vector-ref entries at)) at)))
               (loop (+ at 3))))))))

;; The entries are full: leave out the holes, and take a size of which at most half is used then.
(define (%make-room! t)
  (let* ((old (dictionary-entries t)) (used (dictionary-used t)) (needed (* 4 (dictionary-count t)))
         (size (let fit ((size 8)) (if (> needed size) (fit (* 2 size)) size)))
         (entries (%new-entries size)))
    (if (> (vector-length entries) 536870912) (error "too many keys in a table"))
    (let loop ((from 0) (to 0))
      (cond ((>= from used)
             (set-dictionary-index! t (%index-of entries to size (dictionary-hash t)))
             (set-dictionary-entries! t entries)
             (set-dictionary-used! t to)
             (set-dictionary-holes! t 0))
            ((eq? (vector-ref old from) %hole) (loop (+ from 3) to))
            (else
             (vector-set! entries to (vector-ref old from))
             (vector-set! entries (+ to 1) (vector-ref old (+ from 1)))
             (vector-set! entries (+ to 2) (vector-ref old (+ from 2)))
             (loop (+ from 3) (+ to 3)))))))

;; Add a key known to be absent.
(define (dictionary-add! t k h v)
  (if (>= (dictionary-used t) (vector-length (dictionary-entries t))) (%make-room! t))
  (let ((at (dictionary-used t)) (entries (dictionary-entries t)) (index (dictionary-index t)))
    (vector-set! entries at k)
    (vector-set! entries (+ at 1) v)
    (vector-set! entries (+ at 2) h)
    (if (eq? (%fxand h 1) 0)
        (%place! index h at)
        ;; Its address may have changed since h was computed. If the others have moved too, the index is
        ;; no longer good for any of them: no number of collections is -1.
        (let ((collections (%gc-count)) (last (- (vector-length index) 1)))
          (%place! index ((dictionary-hash t) k) at)
          (if (not (eq? (vector-ref index last) collections))
              (vector-set! index last (if (vector-ref index last) -1 collections)))))
    (set-dictionary-used! t (+ at 3))))

(define (dictionary-set! t k v)
  (let* ((h (%code-of t k)) (at (dictionary-find t k h)))
    (if (%fx>= at 0)
        (vector-set! (dictionary-entries t) (+ at 1) v)
        (dictionary-add! t k h v))))

(define (dictionary-ref t k default)
  (let ((at (dictionary-find t k (%code-of t k))))
    (if (%fx>= at 0) (vector-ref (dictionary-entries t) (%wrap+ at 1)) default)))

;; The index still leads to the hole, so that a search goes on behind it.
(define (dictionary-delete! t k)
  (let ((at (dictionary-find t k (%code-of t k))) (entries (dictionary-entries t)))
    (when (>= at 0)
      (vector-set! entries at %hole)
      (vector-set! entries (+ at 1) #f)
      (set-dictionary-holes! t (+ (dictionary-holes t) 1)))))

(define (dictionary-copy t)
  (make-dictionary (vector-copy (dictionary-index t)) (vector-copy (dictionary-entries t))
                   (dictionary-used t) (dictionary-holes t) (dictionary-hash t) (dictionary-same? t)
                   (dictionary-words? t) (dictionary-note t)))

;; (f key value acc), from the last entry to the first: handy to build lists. f may delete entries, and change values.
(define (dictionary-fold-back f acc t)
  (let ((entries (dictionary-entries t)))
    (let loop ((at (- (dictionary-used t) 3)) (acc acc))
      (cond ((< at 0) acc)
            ((eq? (vector-ref entries at) %hole) (loop (- at 3) acc))
            (else (loop (- at 3) (f (vector-ref entries at) (vector-ref entries (+ at 1)) acc)))))))

;;; ---------------------------------------------------------------- Identities

(define (make-identities) (make-dictionary-for %eq-hash (lambda (a b) (eq? a b)) #t #f))
(define (identity-ref t x default) (dictionary-ref t x default))
(define (identity-set! t x value) (dictionary-set! t x value))
