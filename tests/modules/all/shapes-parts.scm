(define-record square side)
(define (area s) (squared (square-side s)))
(define (squared x) (* x x))
