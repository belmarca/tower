;; Macros and their procedures that use macros and procedures of the library while they run. Those who use this module define
;; the same names.
(export matched checked second named locked mapped own-map here)
(define (first-of x) (match x ((a b) a) (_ (error "not two:" x))))
(define (sure x) (assert x) x)
(define (second-of x) (let-values (((a b) (apply values x))) b))
(define (number-of s) (case s (("one") 1) (("two" "zwei") 2) (else (error "no number:" s))))
(define mutex (new-mutex))
(define (with-lock x) (with-mutex mutex (list 'quote (list 'locked x))))
(define-macro (matched x) (first-of x))
(define-macro (checked x) (sure x))
(define-macro (second x) (second-of x))
(define-macro (named s) (number-of s))
(define-macro (locked x) (with-lock x))
(define-macro (mapped . l) `(vector ,@(map (lambda (x) `(+ 1 ,x)) l)))
;; A name of the library that this module has itself.
(define (reverse l) (cons 'vector l))
(define-macro (own-map . l) (reverse (map (lambda (x) (match x ((a . b) a) (_ x))) l)))
(define (here) (vector (matched (1 2)) (checked 3) (second (4 5)) (named "zwei") (locked 6) (mapped 7 8) (own-map (9 10) 11)))
