(define (f x) (set! x (+ x 1)) (specialized (+ 1 x)))
(print (f 1))
