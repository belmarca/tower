;;; SRFI 69: basic hash tables. The tables are those of lib/r7rs/tables.scm, which says what holds for objects that
;;; move, and for threads. What the text leaves open:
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
          (only (tower core) dictionary? make-dictionary-for dictionary-ref dictionary-set! dictionary-delete! dictionary-copy
                dictionary-count dictionary-fold-back dictionary-find dictionary-add! dictionary-entries dictionary-used
                dictionary-code dictionary-note %hole
                %eq-hash %eqv-hash %equal-hash %text-hash %stable-hash %text=? %code %hash))
  (begin

    ;; ---- Hash functions

    (define (within h bound) (if (null? bound) h (modulo h (car bound))))
    (define (hash x . bound) (within (%stable-hash x) bound))
    (define (hash-by-identity x . bound)
      (within (if (or (pair? x) (vector? x) (string? x) (bytevector? x)) 7 (%stable-hash x)) bound))
    (define (string-hash s . bound) (within (quotient (string-code s) 2) bound))
    (define (string-ci-hash s . bound) (within (quotient (string-ci-code s) 2) bound))

    ;; What the tables use: even numbers, or odd ones if they depend on an address.
    (define (string-code s) (%code (%text-hash s)))
    (define (string-ci-code s) (string-code (string-foldcase s)))
    ;; Numbers that are = have the same value as inexact numbers, but for the two zeros.
    (define (number-code x) (%code (%hash (+ (inexact x) 0.0))))

    ;; For equivalences that we know: our code; the same for two arguments; whether the code of fixnums and symbols
    ;; is that of eq?; and what `hash-table-hash-function' returns.
    (define known
      (list (list eq? %eq-hash (lambda (a b) (eq? a b)) #t hash-by-identity)
            (list eqv? %eqv-hash eqv? #t hash)
            (list equal? %equal-hash equal? #t hash)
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
             (k (or (assq same? known) (list same? %equal-hash same? #t hash)))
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
    (define (hash-table-delete! t key) (dictionary-delete! t key))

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
    (define (hash-table-walk t f) (hash-table-fold t (lambda (key value acc) (f key value) acc) #f))
    (define (hash-table-keys t) (dictionary-fold-back (lambda (k v l) (cons k l)) '() t))
    (define (hash-table-values t) (dictionary-fold-back (lambda (k v l) (cons v l)) '() t))
    (define (hash-table->alist t) (dictionary-fold-back (lambda (k v l) (cons (cons k v) l)) '() t))
    (define (hash-table-copy t) (dictionary-copy t))
    (define (hash-table-merge! t from)
      (hash-table-walk from (lambda (key value) (dictionary-set! t key value)))
      t)))
