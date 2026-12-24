(export area make-square square scaled scale unit level get-level deep)
(define-record square-shape side)
(define make-square make-square-shape)
(define unit 1)
(define level 0)
(define (get-level) level)
(define (set-level! x) (set! level x))
(define (side s) (square-shape-side s))
(define (square x) (* x x))                         ; small: inlined in client.scm
(define (area s) (square (side s)))
(define (scale x)                                   ; not inlined, as it calls itself
  (if (< x 0) (- (scale (- x))) (* 10 x)))
(define (scaled x) (list 'scaled (scale x)))
(define (deep x) (if (= x 0) (car x) (+ 1 (deep (- x 1)))))
