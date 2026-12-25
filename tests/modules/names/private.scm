;; Macros that expand to what this module does not export, to a name that the user has not
;; imported, to a macro that became a procedure, and to symbols that are data.
(export call-helpers call-size kind guarded red)
(define (helper x) (list 'private-helper x))
(define (assert x) (list 'private-assert x))
(define-macro (unless a b) `(list 'private-unless ,a ,b))
(define-macro (call-helpers x) `(list (helper ,x) (assert ,x) (unless #f ,x)))
(define-macro (size x) `(list 'private-macro ,x))
(define-macro (call-size x) `(,(own-name size) ,x))
(define (size x) (list 'private-size x))
(define red 1)
(define-macro (kind x) `(case ,x ((when) 'is-when) ((red) (list 'is-red red)) (else 'other)))
(define-macro (guarded x) `(match ,x (a (when (pair? a)) 'pair) (_ 'none)))
