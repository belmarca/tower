;; Ends for the compiler, though it would not at run time: after a while, l is forgotten.
(define (tree l) (+ (tree (cons 1 l)) (tree (cons 2 l))))
(define (go) (specialized (tree '())))
