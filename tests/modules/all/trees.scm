;; Procedures with direct versions (docs/DIRECT.md), which only procedures of the same module call directly.
(export tree leaves count-leaves lengths)
(define (tree d) (if (= d 0) 'leaf (cons (tree (- d 1)) (tree (- d 1)))))
(define (leaves t) (if (pair? t) (+ (leaves (car t)) (leaves (cdr t))) 1))
(define (count-leaves d) (leaves (tree d)))
(define (lengths t) (if (pair? t) (+ (lengths (car t)) (lengths (cdr t))) (vector-length t)))
