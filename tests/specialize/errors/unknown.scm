(define (f x) (specialized (+ 1 (as-known x))))
(print (f 1))
