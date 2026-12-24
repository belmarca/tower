;; Defines before it uses: a new export elsewhere does not change what is ours.
(export first)
(define (area x) (list 'first-area x))
(define-macro (plain x) `(list 'first-plain ,x))
(use "shapes.scm")
(define (first) (list (area 1) (plain 2) (double-area 3) (map area '(4))))
