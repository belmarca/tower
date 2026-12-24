(include "../show.scm")
(define (list . l) l)
(define-macro (unless c . body) (list 'if c #f (cons 'begin body)))
(show (unless #f 1 2 3) (unless #t 1))
; the result is expanded again
(define-macro (my-or . l)
  (if (null? l) #f
      (if (null? (cdr l)) (car l)
          (let ((g (make-symbol "g")))
            (list 'let (list (list g (car l))) (list 'if g g (cons 'my-or (cdr l))))))))
(show (my-or) (my-or 1) (my-or #f 2) (my-or #f #f 3) (let ((g 5)) (my-or #f g)))
; to definitions, at top level and in a body
(define-macro (def2 a b v) (list 'begin (list 'define a v) (list 'define b v)))
(def2 p q (+ 1 2))
(show p q)
(define (f) (def2 a b 5) (define c 6) (+ a b c))
(show (f))
; to a macro definition, used at once
(define-macro (def-const name v) (list 'define-macro (list name) v))
(def-const five 5)
(show (five))
(begin (define-macro (m1 x) (list '+ x 1)) (define (use) (m1 5)) (show (use)))
; expanded exactly once
(define count 0)
(define-macro (counted) (set! count (+ count 1)) count)
(define (g) (counted))
(g) (g) (g)
(show (g) count)
; macros can use global state and procedures
(define table '())
(define-macro (register x) (set! table (cons x table)) (list 'quote x))
(show (register a) (register b))
(show table)
; optional and dotted parameters
(define-macro (opt a . b) (list 'quote (list a b)))
(show (opt 1) (opt 1 2 3))
; big expansion: nesting is limited by memory only
(define (nest n) (if (= n 0) 0 (list '+ 1 (nest (- n 1)))))
(define-macro (nested n) (nest n))
(show (nested 100))
(define (nest-let n) (if (= n 0) 'x (list 'let (list (list 'x (list '+ 'x 1))) (nest-let (- n 1)))))
(define-macro (nested-let n) (list 'let '((x 0)) (nest-let n)))
(show (nested-let 100))
; call/cc and macros
(define-macro (escape) (call/cc (lambda (k) (k ''escaped) 5)))
(show (escape))
(include "included.inc")
(show included)
