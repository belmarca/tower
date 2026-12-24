;; Small: a functional language with lexical scope, closures and assignment. Its programs
;; are lists of definitions and expressions; the value is that of the last expression.
;;
;;   x  1  "s"  #t  (quote d)  (if a b c)  (lambda (x ...) e ...)  (let ((x e) ...) e ...)
;;   (begin e ...)  (set! x e)  (f e ...)  (define x e)  (define (f x ...) e ...)
;;
;; An ordinary interpreter, with four things in mind for when it is specialized:
;;   - The environment is a list ((name boxed? . value) ...): the names are known, so the
;;     list disappears, and only the values that are not known remain, as variables.
;;   - Defined procedures are in it as text, ((#f . definitions) ...), and become a procedure
;;     when one looks them up. So each call of a defined procedure is a known call. (In a box
;;     that is filled later, it would be a load, a test and a call of something unknown.)
;;   - Only variables that are assigned to somewhere have a box. To find out, the interpreter
;;     looks through the program each time; when that is known, it costs nothing.
;;   - Procedures are procedures of Tower, with a fixed number of parameters.

(define (run-small program) (run-forms program small-primitives (lambda (value env) value)))

;; For the REPL: what was defined stays.
(define (small-session)
  (let ((env small-primitives))
    (lambda (program) (run-forms program env (lambda (value new) (set! env new) value)))))

(define (run-forms forms env return)     ; return: gets the value and the environment
  (define (variables l)                  ; a box for each, which is filled when we come to the definition
    (match l
      (() env)
      ((('define (f . _) . _) . rest) (variables rest))
      ((('define x _) . rest) (cons (binding x #t (void)) (variables rest)))
      ((_ . rest) (variables rest))))
  (let ((env (cons (cons #f forms) (variables forms))))
    (let loop ((l forms) (value (void)))
      (match l
        (() (return value env))
        ((('define (f . _) . _) . rest) (loop rest value))
        ((('define x e) . rest)
         (set-box-value! (box-of x env) (as-named x (evaluate-small e env)))
         (loop rest (void)))
        ((x . rest) (loop rest (evaluate-small x env)))))))

(define (look-up x env)
  (match env
    (() (error "small: unknown variable" x))
    (((#f . forms) . rest)
     (let ((d (definition-of x forms)))
       (if d (make-procedure x (cdadr d) (cddr d) env) (look-up x rest))))
    (((name boxed? . value) . rest)
     (cond ((not (eq? name x)) (look-up x rest)) (boxed? (box-value value)) (else value)))))
(define (definition-of x forms)          ; (define (x parameter ...) expression ...)
  (match forms
    (() #f)
    ((('define (f . _) . _) . rest) (if (eq? f x) (car forms) (definition-of x rest)))
    ((_ . rest) (definition-of x rest))))
(define (box-of x env)
  (let ((b (assq x env)))
    (if (and b (cadr b)) (cddr b) (error "small: only a variable can be assigned to:" x))))

(define-record box value)
(define (binding name boxed? value)
  (cons name (cons boxed? (if boxed? (make-box value) (as-named name value)))))

(define (evaluate-small x env)
  (match x
    ((? symbol?) (look-up x env))
    (('quote d) d)
    (('if a b c) (if (evaluate-small a env) (evaluate-small b env) (evaluate-small c env)))
    (('lambda params . body) (make-procedure 'lambda params body env))
    (('let bindings . body)
     (let ((values (map (lambda (b) (evaluate-small (cadr b) env)) bindings)))
       (evaluate-body body (extend (map car bindings) values body env))))
    (('begin . body) (evaluate-body body env))
    (('set! x e) (set-box-value! (box-of x env) (evaluate-small e env)))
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
        (binding 'symbol? #f symbol?)
        (binding 'vector-ref #f vector-ref) (binding 'vector-set! #f vector-set!) (binding 'make-vector #f (lambda (n x) (make-vector n x)))
        (binding 'print #f (lambda (x) (print x)))))

(define-language small (run run-small) (session small-session))
