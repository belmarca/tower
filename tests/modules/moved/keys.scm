;; A global variable that only this module knows, and a constant that is changed: then a collection of new objects looks
;; at all static data of the module, where the value of the variable is, too. It must not copy the object twice.
(export change-key! key-among?)
(define key #f)
(define (change-key! x) (set-car! '(1 2 3) x) (set! key x))
(define (key-among? l) (and (pair? l) (or (eq? (car l) key) (key-among? (cdr l)))))
