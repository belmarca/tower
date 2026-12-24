;; Would not end at run time either: twice as much with each step.
(define (tree l) (+ (tree (cons 1 l)) (tree (cons 2 l))))
(print (specialized (tree '())))
