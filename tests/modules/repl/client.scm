(use "shapes.scm")
(export square-of-area scaled-here)
(define (square-of-area n) (square (area (make-square n))))
(define (scaled-here x) (list 'here (scale x)))
