;; Macros for others, which use each other and what the module defines.
(export area double-area assert when when-twice show-shapes plain)
(define-macro (area x) `(list 'shapes-area ,x))
(define-macro (double-area x) `(list 'double (area ,x) (,(own-name area) ,x)))
(define (assert x) (list 'shapes-assert x))              ; the library has a macro of this name
(define-macro (when x) `(list 'shapes-when ,x))
(define-macro (when-twice x) `(list (when ,x) (assert ,x) (unless #f ,x)))
(define (plain x) (list 'plain x))
(define (show-shapes) (list (area 1) (double-area 2) (assert 3) (when 4) (when-twice 5)))
