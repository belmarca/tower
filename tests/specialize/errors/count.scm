;; n grows, and as-known forbids to forget it.
(define (count-up n x) (if (> n x) n (count-up (+ (as-known n) 1) x)))
(define (go x) (specialized (count-up 0 x)))
(print (go 10))
