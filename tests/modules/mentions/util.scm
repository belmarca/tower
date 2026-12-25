;; Macros that mention what the module has, for files that define the same names before or after.
(export twice help area circle shape round-shape measured)
(define (area x) (vector 'util-area x))
(define (assist x) (vector 'util-assist x))              ; not exported
(define-macro (twice x) `(area (area ,x)))
(define (expansion x) `(assist ,x))
(define-macro (help x) (expansion x))
;; circle is a keyword here. Another macro may pass it on.
(define (circle r) (vector 'util-circle r))
(define-macro (shape kind r) (if (eq? kind 'circle) `(vector 'round ,r) `(vector 'other ,kind ,r)))
(define-macro (round-shape r) `(vector (shape circle ,r) (circle ,r)))
;; This makes names from `area': room-area.
(define-macro (measured name) `(define-record ,name area))
