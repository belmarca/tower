#lang ../../examples/languages/small
(define (last l)
  (if (null? (cdr l))
      (car l)
      (last (cdr l))))
(define (go l)
  (+ 1
     (last l)))
(print (go (cons 1 (cons 2 (quote ())))))
(print (+ 1 (go 5)))
