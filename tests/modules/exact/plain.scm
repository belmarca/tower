;; A module without exact numbers: its own arithmetic is that of fixnums, also where it is
;; inlined. But it can keep, compare and print any object.
(use "big.scm" huge maximum next scale)
(export add same? count-of show over beyond plain-half)
(define (add a b) (+ a b))
(define (same? a b) (eqv? a b))
(define (count-of keys) (let ((t (make-table))) (for-each (lambda (k) (table-set! t k #t)) keys) (table-count t)))
(define (show x) (with-output-to-string (lambda () (write x))))
(define (over) (+ maximum 1))                            ; an error, though both are constants
(define (beyond) (list (next maximum) (scale 5)))        ; not here: these belong to big.scm
(define plain-half '1/2)                                 ; a symbol
