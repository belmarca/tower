(use "shapes.scm")
(use "first.scm")
(use "second.scm")
(include "library.scm")

;; ---- A macro from a module, then a definition
(define (before x) (area x))             ; expanded with the macro
(define (area x) (list 'main-area x))
(define (after x) (area x))
(print (before 1) (after 2) (map area '(3)) (double-area 4) (double-area (area 5)))
(print (when 6) (assert 7) (when-twice (when 8)) (show-shapes) (first))

(print (second))

;; ---- A macro of the same file, then a definition; and the reverse
(define-macro (size x) `(list 'macro ,x))
(define (size-before x) (size x))
(define (size x) (list 'procedure x))
(define (size-after x) (size x))
(define (weight x) (list 'procedure x))
(define (weight-before x) (weight x))
(define-macro (weight x) `(list 'macro ,x))
(define (weight-after x) (weight x))
(print (size-before 1) (size-after 2) (weight-before 3) (weight-after 4))

;; ---- As macros again
(define-macro (area x) `(list 'main-macro ,x))
(define-macro (unless x) `(list 'main-unless ,x))
(print (area 1) (double-area 2) (unless 3) (when-twice 4))
