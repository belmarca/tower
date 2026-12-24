;; Ends, but the residual program has a case for each of the 2^24 possible answers.
(define (ask n l) (if (= n 0) (print l) (if (read-byte) (ask (- n 1) (cons 'yes l)) (ask (- n 1) (cons 'no l)))))
(specialized (ask 24 '()))
