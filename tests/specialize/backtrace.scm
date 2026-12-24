#lang ../../examples/languages/small
(define (sum l)
  (if (null? l) 0
      (+ (car l) (sum (cdr l)))))
(define (average l n)
  (quotient (sum l)
            n))
(print (average (cons 1 (cons 5 (quote ()))) 2))
(print (+ 1 (average (cons 1 (cons 5 6)) 2)))
