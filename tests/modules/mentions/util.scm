;; Macros that mention what the module has, for files that define the same names before or after.
(export twice help area circle shape round-shape measured draw color paint)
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
;; Keywords that are also in the expansion, exported or not; and in a table.
(define (square x) (vector 'util-square x))
(define-macro (draw what . l)
  (match what
    ('circle `(vector 'draw (circle ,@l)))
    (('square n) `(vector 'draw (square ,n) ,@l))
    (_ `(vector 'draw-something ,what (circle 0) (square 0)))))
(define (red) 'util-red)
(define colors '((red . 1) (circle . 2)))
(define-macro (color name) (let ((c (assq name colors))) (if c (cdr c) `(vector 'no-color ,name))))
;; With own-name, circle is only a keyword, and else what the user wrote.
(define-macro (paint what x) (if (eq? what 'circle) `(,(own-name circle) ,x) `(vector 'paint ,what (,(own-name circle) ,x))))
