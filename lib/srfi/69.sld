;;; SRFI 69: basic hash tables. The tables are those of lib/r7rs/tables.scm, which says how they are made, and
;;; what holds for objects that move, and for threads. What the text leaves open:
;;;
;;; - Keys, values and associations come in the order of insertion.
;;; - Procedures that walk through a table may delete associations and change values. Whether they
;;;   see those that they add is not specified.
;;; - The hash function of a user gets one argument, the key, and returns an exact integer. For eq?, eqv?, equal?,
;;;   string=?, string-ci=? and = there is one already, which is better than what can be written: it knows addresses.
;;;   Called directly, `hash' and `hash-by-identity' give all records of a program the same number.
;;; - A key that is changed while it is in a table may not be found again; what else is there is still found.

(define-library (srfi 69)
  (export make-hash-table hash-table? alist->hash-table hash-table-equivalence-function hash-table-hash-function
          hash-table-ref hash-table-ref/default hash-table-set! hash-table-delete! hash-table-exists? hash-table-update!
          hash-table-update!/default hash-table-size hash-table-keys hash-table-values hash-table-walk hash-table-fold
          hash-table->alist hash-table-copy hash-table-merge!
          hash string-hash string-ci-hash hash-by-identity)
  (import (scheme base) (scheme char) (scheme cxr)
          (rename (only (tower core) dictionary? make-dictionary-for dictionary-ref dictionary-set! dictionary-count
                        dictionary-find dictionary-add! dictionary-entries dictionary-used dictionary-holes
                        set-dictionary-holes! dictionary-index dictionary-code dictionary-hash dictionary-same?
                        dictionary-words? dictionary-note make-dictionary %hole
                        %eq-hash %code %hash %mix %text=? text-chars string-hash symbol-hash
                        fixnum? bignum? ratio? %fxand %fxor %wrap+ %wrap- %wrap* %shift-left %shift-right)
                  (string-hash bytes-hash)))
  (begin

    ;; ---- Codes: even numbers, or odd ones if they depend on an address

    ;; Another kind of number that eqv? compares by value must be added here.
    (define (eqv-code x)
      (if (or (bignum? x) (ratio? x)) (%code (%hash x)) (%eq-hash x)))

    ;; For equal?. Keys may be circular, or large: only their first 255 nodes count. Fewer would be faster for
    ;; keys that differ at once, but those that do not all have the same code. A position in a game is a
    ;; list of 100 nodes, and to find it, equal? has to look at all of them anyway.
    (define (equal-code x)
      (cond ((or (pair? x) (vector? x))
             (let ((s (hash-nodes 255 x)))
               (%fxor (%code (%shift-right s 10)) (%fxand (%shift-right s 8) 1))))
            ((string? x) (string-code x))
            ((bytevector? x) (%code (+ 1 (bytes-hash x))))
            (else (eqv-code x))))

    ;; s is a fixnum: bits 0-7, how many nodes we may still look at; bit 8, whether an address has been used;
    ;; bit 9, that none may be; the others, a hash code of what we have seen.
    (define (hash-nodes s x)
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
                     ((eq? (%fxand s 512) 0) (blend (%fxor s 256) h))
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
    (define (text-hash s)
      (let ((chars (text-chars s)))
        (if (bytevector? chars)
            (bytes-hash chars)
            (let* ((n (vector-length chars)) (bytes (make-bytevector n 0)))
              (let loop ((i 0) (h n) (wide? #f))
                (if (= i n)
                    (if wide? h (bytes-hash bytes))
                    (let ((c (char->integer (vector-ref chars i))))
                      (if (< c 256) (bytevector-u8-set! bytes i c))
                      (loop (+ i 1) (%mix (%wrap+ (%wrap* h 31) c)) (or wide? (>= c 256))))))))))
    (define (string-code s) (%code (text-hash s)))
    (define (string-ci-code s) (string-code (string-foldcase s)))
    ;; Numbers that are = have the same value as inexact numbers, but for the two zeros.
    (define (number-code x) (%code (%hash (+ (inexact x) 0.0))))

    ;; ---- Hash functions

    ;; For everybody: not negative, and it stays the same when objects move. Of an object that has nothing to hash
    ;; but its address, it only says that there is one.
    (define (stable-hash x)
      (if (or (pair? x) (vector? x))
          (%shift-right (%code (%shift-right (hash-nodes 767 x) 10)) 1)
          (let ((h (equal-code x))) (if (eq? (%fxand h 1) 0) (%shift-right h 1) 7))))
    (define (within h bound) (if (null? bound) h (modulo h (car bound))))
    (define (hash x . bound) (within (stable-hash x) bound))
    (define (hash-by-identity x . bound)
      (within (if (or (pair? x) (vector? x) (string? x) (bytevector? x)) 7 (stable-hash x)) bound))
    (define (string-hash s . bound) (within (quotient (string-code s) 2) bound))
    (define (string-ci-hash s . bound) (within (quotient (string-ci-code s) 2) bound))

    ;; For equivalences that we know: our code; the same for two arguments; whether the code of fixnums and symbols
    ;; is that of eq?; and what `hash-table-hash-function' returns.
    (define known
      (list (list eq? %eq-hash (lambda (a b) (eq? a b)) #t hash-by-identity)
            (list eqv? eqv-code eqv? #t hash)
            (list equal? equal-code equal? #t hash)
            (list string=? string-code %text=? #f string-hash)
            (list string-ci=? string-ci-code string-ci=? #f string-ci-hash)
            (list = number-code = #f (lambda (x) (quotient (number-code x) 2)))))

    (define (code-function f)
      (lambda (key)
        (let ((h (f key)))
          (if (not (exact-integer? h)) (error "the hash function of a table did not return an exact integer:" h key))
          (%code (%hash h)))))

    ;; ---- Tables

    (define (make-hash-table . options)
      (let* ((same? (if (pair? options) (car options) equal?))
             (f (if (and (pair? options) (pair? (cdr options))) (cadr options) #f))
             (k (or (assq same? known) (list same? equal-code same? #t hash)))
             (public (list-ref k 4)))
        (if (or (not f) (eq? f public))
            (make-dictionary-for (cadr k) (caddr k) (cadddr k) (cons same? public))
            (make-dictionary-for (code-function f) (caddr k) #f (cons same? f)))))

    (define (hash-table? x) (dictionary? x))
    (define (hash-table-equivalence-function t) (car (dictionary-note t)))
    (define (hash-table-hash-function t) (cdr (dictionary-note t)))
    (define (hash-table-size t) (dictionary-count t))

    (define (alist->hash-table l . options)
      (let ((t (apply make-hash-table options)))
        (for-each (lambda (p) (if (not (hash-table-exists? t (car p))) (dictionary-set! t (car p) (cdr p)))) l)
        t))

    ;; The place of a key among the entries, or a negative number.
    (define (place t key) (dictionary-find t key (dictionary-code t key)))
    (define (value-at t at) (vector-ref (dictionary-entries t) (+ at 1)))

    (define (hash-table-ref t key . thunk)
      (let ((at (place t key)))
        (cond ((>= at 0) (value-at t at))
              ((pair? thunk) ((car thunk)))
              (else (error "hash-table-ref: there is no such key:" key)))))
    (define (hash-table-ref/default t key default) (dictionary-ref t key default))
    (define (hash-table-exists? t key) (>= (place t key) 0))
    (define (hash-table-set! t key value) (dictionary-set! t key value))
    ;; The index still leads to the hole, so that a search goes on behind it.
    (define (hash-table-delete! t key)
      (let ((at (place t key)) (entries (dictionary-entries t)))
        (when (>= at 0)
          (vector-set! entries at %hole)
          (vector-set! entries (+ at 1) #f)
          (vector-set! entries (+ at 2) -1)
          (set-dictionary-holes! t (+ (dictionary-holes t) 1)))))

    ;; Search once, unless f or the thunk have changed the table.
    (define (hash-table-update! t key f . thunk)
      (let ((at (place t key)) (entries (dictionary-entries t)) (used (dictionary-used t)))
        (define (same-place?) (and (eq? entries (dictionary-entries t)) (= used (dictionary-used t))))
        (if (>= at 0)
            (let* ((found (vector-ref entries at)) (value (f (value-at t at))))
              (if (and (same-place?) (eq? found (vector-ref entries at)))
                  (vector-set! entries (+ at 1) value)
                  (dictionary-set! t key value)))
            (let ((value (f (if (pair? thunk) ((car thunk)) (error "hash-table-update!: there is no such key:" key)))))
              (if (same-place?)
                  (dictionary-add! t key (dictionary-code t key) value)
                  (dictionary-set! t key value))))))
    (define (hash-table-update!/default t key f default)
      (hash-table-update! t key f (lambda () default)))

    ;; ---- All associations

    (define (hash-table-fold t f acc)
      (let ((entries (dictionary-entries t)) (used (dictionary-used t)))
        (let loop ((at 0) (acc acc))
          (cond ((>= at used) acc)
                ((eq? (vector-ref entries at) %hole) (loop (+ at 3) acc))
                (else (loop (+ at 3) (f (vector-ref entries at) (vector-ref entries (+ at 1)) acc)))))))
    ;; The same from the last to the first: handy to build lists.
    (define (collect t f)
      (let ((entries (dictionary-entries t)))
        (let loop ((at (- (dictionary-used t) 3)) (l '()))
          (cond ((< at 0) l)
                ((eq? (vector-ref entries at) %hole) (loop (- at 3) l))
                (else (loop (- at 3) (cons (f (vector-ref entries at) (vector-ref entries (+ at 1))) l)))))))
    (define (hash-table-walk t f) (hash-table-fold t (lambda (key value acc) (f key value) acc) #f))
    (define (hash-table-keys t) (collect t (lambda (k v) k)))
    (define (hash-table-values t) (collect t (lambda (k v) v)))
    (define (hash-table->alist t) (collect t (lambda (k v) (cons k v))))
    (define (hash-table-copy t)
      (make-dictionary (vector-copy (dictionary-index t)) (vector-copy (dictionary-entries t))
                       (dictionary-used t) (dictionary-holes t) (dictionary-hash t) (dictionary-same? t)
                       (dictionary-words? t) (dictionary-note t)))
    (define (hash-table-merge! t from)
      (hash-table-walk from (lambda (key value) (dictionary-set! t key value)))
      t)))
