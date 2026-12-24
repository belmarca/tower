;; Tower's own evaluator (lib/eval.scm), applied to known expressions.
;;
;;     (core (lambda (x) (+ x 1)))
;;
;; The macro does what the front end of the compiler does, for a small part of the
;; language: it resolves the names. What it makes is evaluated by eval-core. This file
;; exists to see what partial evaluation makes of that: see docs/SPECIALIZE.md.

(define-record local name)               ; a variable: for eval-core, any record will do

(define core-primitives
  '((+ 2) (- 2) (* 2) (quotient 2) (remainder 2) (= 2) (< 2) (> 2) (eq? 2) (cons 2) (car 1) (cdr 1)
    (pair? 1) (null? 1) (vector-ref 2) (vector-set! 3) (vector-length 1)))

(define (resolve x env)
  (define (all l) (map (lambda (x) (resolve x env)) l))
  (define (extended names) (append (map (lambda (n) (cons n (make-local n))) names) env))
  (define (variables names env) (map (lambda (n) (cdr (assq n env))) names))
  (match x
    ((? symbol?) (let ((v (assq x env))) (if v (cdr v) (list 'global x))))
    (('quote d) x)
    (('if a b c) (cons 'if (all (cdr x))))
    (('begin . l) (cons 'begin (all l)))
    (('set! v e) (list 'set-local! (cdr (assq v env)) (resolve e env)))
    (('lambda names e)
     (let ((env (extended names))) (list 'lambda #f (variables names env) #f (resolve e env) x)))
    (('let bindings e)
     (let ((env2 (extended (map car bindings))))
       (list 'let (map list (variables (map car bindings) env2) (all (map cadr bindings))) (resolve e env2))))
    (('letrec bindings e)
     (let ((env (extended (map car bindings))))
       (list 'letrec
             (map (lambda (v b) (list v (resolve (cadr b) env))) (variables (map car bindings) env) bindings)
             (resolve e env))))
    ((f . args)
     (if (and (symbol? f) (not (assq f env)) (assq f core-primitives) (= (length args) (cadr (assq f core-primitives))))
         (cons 'prim (cons f (all args)))
         (cons 'call (all x))))
    (_ (list 'quote x))))

(define-macro (core x) `(specialized (eval-core ',(resolve x '()))))
