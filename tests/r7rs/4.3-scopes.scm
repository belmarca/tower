;; Section 4.3: whose name is it? Macros in bodies that define names, their own and those they are
;; given, and macros that define macros. After the examples in M. Flatt, "Binding as Sets of Scopes"
;; (POPL 2016), with syntax-rules alone, so that other implementations can run them. Those with
;; procedural macros are in tower-syntax.scm.
(import (scheme base) (scheme case-lambda) (check))

;; What a macro inserts is not captured, what it gets is not captured by what it inserts.
(check (let ((x 1)) (let-syntax ((m (syntax-rules () ((_) x)))) (let ((x 2)) (m)))) => 1)
(check (let ((x 1)) (define-syntax m (syntax-rules () ((_) x))) (let ((x 2)) (m))) => 1)
(check (let-syntax ((m (syntax-rules () ((_ e) (let ((x 1)) e))))) (let ((x 2)) (m x))) => 2)
(check (let ((x 1)) (define-syntax m (syntax-rules () ((_ y) (let ((y 2)) (list x y))))) (m x)) => '(1 2))
(define-syntax or2 (syntax-rules () ((_ a b) (let ((t a)) (if t t b)))))
(check (let ((t 5) (if list)) (or2 #f t)) => 5)

;; Use-site scopes: the operand has all the scopes of the macro's own x, as both are from this body.
(check (let ()
         (define-syntax identity (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))
         ((identity x) 'ok))
       => 'ok)
(check (let ()
         (define-syntax identity (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))
         (define f (identity x))
         (f 'ok))
       => 'ok)
(define-syntax top-identity (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))
(check ((top-identity x) 'ok) => 'ok)
(define top-f (top-identity x))
(check (top-f 'ok) => 'ok)
(check (letrec-syntax ((identity (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))) ((identity x) 'ok)) => 'ok)
(check (let-syntax ((identity (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))) ((identity x) 'ok)) => 'ok)
;; Two such macros, one in the expansion of the other
(check (let ()
         (define-syntax inner (syntax-rules () ((_ misc) (lambda (x) (let ((misc 'other)) x)))))
         (define-syntax outer (syntax-rules () ((_ misc) (lambda (y) (let ((misc 'outer)) ((inner x) y))))))
         (list ((outer y) 'a) ((outer x) 'b)))
       => '(a b))
;; ... but a definition of the operand is for all to see
(check (let () (define-syntax define-identity (syntax-rules () ((_ id) (define id (lambda (x) x))))) (define-identity f) (f 5)) => 5)
(check (let () (define-syntax define-five (syntax-rules () ((_ misc) (begin (define misc 5) x)))) (define-five x)) => 5)
(check (let ()
         (define-syntax def (syntax-rules () ((_ id e) (define id e))))
         (define-syntax def2 (syntax-rules () ((_ id e) (def id e))))
         (def2 a 1) (def b (+ a 1)) (list a b))
       => '(1 2))
(check (let ()
         (define-syntax def-syntax (syntax-rules () ((_ id e) (define-syntax id (syntax-rules () ((_) e))))))
         (define x 1) (def-syntax get x) (get))
       => 1)

;; A macro that defines, in a body, a name of its own that is also the operand's
(check (let () (define-syntax both (syntax-rules () ((_ y) (begin (define x 1) (define y 2) (list x y))))) (both x)) => '(1 2))
(check (let () (define-syntax both (syntax-rules () ((_ y) (begin (define y 2) (define x 1) (list x y))))) (both x)) => '(1 2))
(check (let () (define-syntax both (syntax-rules () ((_ y) (begin (define x 1) (define y 2))))) (both x) x) => 2)
(check (let () (define-syntax both (syntax-rules () ((_ y) (begin (define x 1) (define y 2) (list x y))))) (let () (both x))) => '(1 2))
(check (let ((x 0)) (define-syntax both (syntax-rules () ((_ y) (begin (define x 1) (define y 2) (list x y)))))
         (list (let () (both x)) (let ((x 5)) (both x) x) x))
       => '((1 2) 2 0))
(define-syntax top-both (syntax-rules () ((_ y get) (begin (define x 1) (define y 2) (define (get) (list x y))))))
(check (let () (top-both x get) (list x (get))) => '(2 (1 2)))
(check (let () (top-both x get) (top-both y get2) (list x y (get) (get2))) => '(2 2 (1 2) (1 2)))
(top-both x get)
(check (list x (get)) => '(2 (1 2)))
(top-both y get2)
(check (list x y (get) (get2)) => '(2 2 (1 2) (1 2)))
;; ... or a parameter's
(check ((lambda (x) (define-syntax both (syntax-rules () ((_ y) (begin (define x 1) (define y 2) (list x y))))) (both x)) 0) => '(1 2))
(check ((lambda (x) (define x 1) x) 0) => 1)
(check ((lambda (x) (define y x) (define z 2) (list x y z)) 0) => '(0 0 2))

;; Definitions after a macro use that has mentioned the same name
(check (let ((x 'outer))
         (define-syntax m (syntax-rules () ((_) x)))
         (define (y) (m))
         (define x 'inner)
         (y))
       => 'inner)
(check (let ((x 'outer))
         (let-syntax ((m (syntax-rules () ((_) x))))
           (define (y) (m))
           (define x 'inner)
           (list x (y))))
       => '(inner outer))
(check (let ((x 'outer))
         (let-syntax ((def (syntax-rules () ((_ id e) (define (id) (list x e))))))
           (def y x)
           (define x 'inner)
           (y)))
       => '(outer inner))
(check (let ((x 'outer))
         (define-syntax def (syntax-rules () ((_ id e) (define (id) (list x e)))))
         (let ()
           (def y x)
           (def z (let ((x 'z)) x))
           (define x 'inner)
           (list (y) (z))))
       => '((outer inner) (outer z)))
(check (let ((f (lambda () 'outer)))
         (define-syntax call (syntax-rules () ((_ id) (define (id) (f)))))
         (let () (call g) (define (f) 'inner) (list (f) (g))))
       => '(inner outer))
;; The macro itself is defined after a definition that uses it
(check (let () (define (f) (m 1)) (define-syntax m (syntax-rules () ((_ x) (list x x)))) (f)) => '(1 1))
(check (let ((m list)) (define (f) (m 1)) (define-syntax m (syntax-rules () ((_ x) 'macro))) (f)) => 'macro)

;; Macros that define macros
(check (let ()
         (define-syntax def-m (syntax-rules () ((_ m given) (begin (define x 1) (define-syntax m (syntax-rules () ((_) (begin (define given 2) x))))))))
         (def-m m x)
         (m))
       => 1)
(define-syntax def-m (syntax-rules () ((_ m given) (begin (define x 1) (define-syntax m (syntax-rules () ((_) (begin (define given 2) x))))))))
(check (let () (def-m m x) (m)) => 1)
(check (let ((x 0)) (def-m m x) (m) x) => 0)
(define-syntax def-getter
  (syntax-rules () ((_ name e) (begin (define hidden e) (define-syntax name (syntax-rules () ((_) hidden)))))))
(def-getter one 1)
(def-getter two 2)
(check (list (one) (two) (let ((hidden 3)) (one))) => '(1 2 1))
(check (let ((hidden 0)) (def-getter three 3) (def-getter four 4) (list (three) (four) hidden)) => '(3 4 0))
(define-syntax def-local
  (syntax-rules () ((_ name x e) (define-syntax name (syntax-rules () ((_ v) (let ((x v)) (let ((y 10)) (list e y)))))))))
(def-local m1 x x)
(def-local m2 y y)
(check (list (m1 1) (m2 2) (let ((y 5)) (m1 y))) => '((1 10) (2 10) (5 10)))
;; (each level names the next)
(define-syntax three-levels
  (syntax-rules ()
    ((_ a) (define-syntax a (syntax-rules () ((_ b x) (define-syntax b (syntax-rules () ((_ y) (let ((t 1)) (list t x y)))))))))))
(check (let ((t 0)) (three-levels a) (a b t) (let ((t 5)) (b t))) => '(1 0 5))
(check (let ((t 0) (x 7)) (three-levels a) (a b x) (let ((x 8)) (b (list t x)))) => '(1 7 (0 8)))

;; Generated variables are distinct
(define-syntax gen
  (syntax-rules () ((_ () (b ...) (r ...)) (let (b ...) (list r ...))) ((_ (v w ...) (b ...) (r ...)) (gen (w ...) ((x v) b ...) (x r ...)))))
(check (gen (1 2 3) () ()) => '(3 2 1))
(define-syntax gen-define
  (syntax-rules ()
    ((_ () (r ...)) (list r ...))
    ((_ (v w ...) (r ...)) (begin (define x v) (gen-define (w ...) (x r ...))))))
(check (let () (gen-define (1 2 3) ())) => '(3 2 1))

;; One operand in two places
(define-syntax twice (syntax-rules () ((_ e) (list (let () e) (let () e)))))
(check (twice (begin (define y 1) (set! y (+ y 1)) y)) => '(2 2))
(define-syntax two-lambdas (syntax-rules () ((_ id e) (list ((lambda (id) e) 1) ((lambda (id) e) 2)))))
(check (two-lambdas x (let ((y x)) (+ x y))) => '(2 4))

;; Constants keep no trace of all this
(define-syntax quoted (syntax-rules () ((_ x ...) (let ((y 1)) '(x ... y #(x ... y) . z)))))
(check (quoted y z) => '(y z y #(y z y) . z))
(check (let () (define-syntax q (syntax-rules () ((_ d) (quote d)))) (q (1 x #(y) . z))) => '(1 x #(y) . z))
(define-syntax same (syntax-rules (a) ((_ a) 'literal) ((_ x) 'other)))
(check (list (same a) (let ((a 1)) (same a)) (let () (define a 1) (same a)) (same b)) => '(literal other other other))
;; ---- case-lambda: each clause binds its own
(define-syntax by-count                  ; the rest parameter is the macro's
  (syntax-rules () ((_ x one more) (case-lambda ((x) one) ((x . rest) (list more rest))))))
(check (let* ((rest 'mine) (f (by-count x (list x rest) (list x rest)))) (list (f 1) (f 1 2 3))) => '((1 mine) ((1 mine) (2 3))))
(define-syntax clauses (syntax-rules () ((_ clause ...) (case-lambda clause ... (rest (cons 'other rest))))))
(check (let* ((rest 0) (f (clauses (() rest) ((a b) (+ a b rest))))) (list (f) (f 1 2) (f 1))) => '(0 3 (other 1)))

(finish)
