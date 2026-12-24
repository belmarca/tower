;; Small: a functional language with lexical scope, closures and assignment. Its programs
;; are lists of definitions and expressions; the value is that of the last expression.
;;
;;   x  1  "s"  #t  (quote d)  (if a b c)  (lambda (x ...) e ...)  (let ((x e) ...) e ...)
;;   (begin e ...)  (set! x e)  (f e ...)  (define x e)  (define (f x ...) e ...)
;;
;; An ordinary interpreter, with three things in mind for when it is specialized:
;;   - The environment is a list ((name boxed? . value) ...): the names are known, so the
;;     list disappears, and only the values that are not known remain, as variables.
;;   - Only variables that are assigned to somewhere have a box. To find out, the interpreter
;;     looks through the program each time; when that is known, it costs nothing.
;;   - Procedures are procedures of Tower, with a fixed number of parameters.

(define (run-small program)
  (run-forms (sort-definitions program) small-primitives (lambda (value env) value)))

;; For the REPL: what was defined stays.
(define (small-session)
  (let ((env small-primitives))
    (lambda (program)
      (run-forms (sort-definitions program) env (lambda (value new) (set! env new) value)))))

;; Definitions of procedures first: they can refer to each other, and to all variables.
(define (sort-definitions program)
  (define (procedure? x) (match x (('define (f . _) . _) #t) (_ #f)))
  (append (filter procedure? program) (remove procedure? program)))

(define (run-forms forms env return)   ; return: gets the value and the environment
  ;; All defined names get a box, which is filled when we come to the definition.
  (let ((env (append (map (lambda (name) (binding name #t (void)))
                          (append-map (lambda (x) (match x
                                                    (('define (f . _) . _) (list f))
                                                    (('define x _) (list x))
                                                    (_ '())))
                                      forms))
                     env)))
    (define (define! name value) (set-box-value! (cddr (assq name env)) (as-named name value)))
    (let loop ((forms forms) (value (void)))
      (match forms
        (() (return value env))
        ((('define (f . params) . body) . rest)
         (define! f (make-procedure f params body env))
         (loop rest (void)))
        ((('define x e) . rest)
         (define! x (evaluate-small e env))
         (loop rest (void)))
        ((x) (return (evaluate-small x env) env))
        ((x . rest) (loop rest (evaluate-small x env)))))))

(define-record box value)
(define (binding name boxed? value)
  (cons name (cons boxed? (if boxed? (make-box value) (as-named name value)))))

(define (evaluate-small x env)
  (match x
    ((? symbol?)
     (let ((b (assq x env)))
       (cond ((not b) (error "small: unknown variable" x))
             ((cadr b) (box-value (cddr b)))
             (else (cddr b)))))
    (('quote d) d)
    (('if a b c) (if (evaluate-small a env) (evaluate-small b env) (evaluate-small c env)))
    (('lambda params . body) (make-procedure 'lambda params body env))
    (('let bindings . body)
     (let ((values (map (lambda (b) (evaluate-small (cadr b) env)) bindings)))
       (evaluate-body body (extend (map car bindings) values body env))))
    (('begin . body) (evaluate-body body env))
    (('set! x e) (set-box-value! (cddr (assq x env)) (evaluate-small e env)))
    ((f . args)
     (let ((f (evaluate-small f env)))
       (apply f (map (lambda (a) (evaluate-small a env)) args))))
    (_ x)))

(define (evaluate-body body env)
  (match body
    ((x) (evaluate-small x env))
    ((x . rest) (evaluate-small x env) (evaluate-body rest env))))

(define (extend names values body env)
  (if (null? names) env
      (cons (binding (car names) (assigned? (car names) body) (car values))
            (extend (cdr names) (cdr values) body env))))

;; Is there a (set! x _) in the body? (A variable of the same name counts too: no harm.)
(define (assigned? x body)
  (match body
    (('quote _) #f)
    (('set! y e) (or (eq? x y) (assigned? x e)))
    ((a . b) (or (assigned? x a) (assigned? x b)))
    (_ #f)))

(define (make-procedure name params body env)
  (define call (as-named name (lambda args (evaluate-body body (extend params args body env)))))
  (as-named name
    (case (length params)
      ((0) (lambda () (call)))
      ((1) (lambda (a) (call a)))
      ((2) (lambda (a b) (call a b)))
      ((3) (lambda (a b c) (call a b c)))
      ((4) (lambda (a b c d) (call a b c d)))
      (else (lambda args (apply call args))))))

(define small-primitives
  (list (binding '+ #f (lambda (a b) (+ a b))) (binding '- #f (lambda (a b) (- a b))) (binding '* #f (lambda (a b) (* a b)))
        (binding 'quotient #f quotient) (binding 'remainder #f remainder)
        (binding '= #f (lambda (a b) (= a b))) (binding '< #f (lambda (a b) (< a b))) (binding '> #f (lambda (a b) (> a b)))
        (binding 'eq? #f eq?) (binding 'not #f not)
        (binding 'cons #f cons) (binding 'car #f car) (binding 'cdr #f cdr) (binding 'pair? #f pair?) (binding 'null? #f null?)
        (binding 'vector-ref #f vector-ref) (binding 'vector-set! #f vector-set!) (binding 'make-vector #f (lambda (n x) (make-vector n x)))
        (binding 'print #f (lambda (x) (print x)))))

(define-language small (run run-small) (session small-session))
