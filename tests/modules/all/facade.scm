(use "shapes.scm")
(export area make-square square? square-side set-square-side! shapes-made twice-map sum-of norm)
(print "facade starts")

(define (twice-map f l) (map f (map f l)))
(define (sum-of . l) (fold-left + 0 l))
