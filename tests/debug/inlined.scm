;; All of this becomes part of `first-ones'. The backtrace still shows who does what: an argument of `add' is computed
;; in the lambda, not in `add'; and the lambda, that went through `wrapped' to `each', has its own line.
(define (add a b)
  (+ (* a 2) b))
(define (each f l)
  (if (null? l) '()
      (let ((x (f (car l))))
        (cons x (each f (cdr l))))))
(define (wrapped f l)
  (each f l))
(define (first-ones l k)
  (wrapped
    (lambda (x)
      (add (car x) k))
    l))
(print (first-ones '((1) (2)) 1))
(print (first-ones '((1) ()) 1))
