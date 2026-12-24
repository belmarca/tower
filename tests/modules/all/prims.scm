;; Replacing a primitive concerns only those who import it.
(export quotient apply)
(define (half n) (/ n 2))
(define (quotient a b) (list 'quotient a b (remainder a b)))
(define (apply f x) (list 'apply f x))
