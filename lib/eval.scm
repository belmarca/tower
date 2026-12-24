;;; eval.scm -- an evaluator for the core language produced by src/expand.scm.
;;;
;;; "Closure generation": an expression is first converted to a procedure from
;;; environments to values, once; running it then involves no analysis at all.
;;; Tail calls, call/cc, errors and garbage collection are inherited from the
;;; system we run on: procedures made here are ordinary procedures.
;;;
;;; The environment is the list of the values of the local variables, innermost
;;; first. Conversion knows it as a list of the variables themselves (records,
;;; unique for each binding), so that a variable becomes an index.

(define (eval-core x) ((%gen x '()) '()))

;; Convert expression x, in the scope of the variables `vars'.
(define (%gen x vars)
  (if (record? x)
      (%gen-local (%variable-index x vars))
      (match x
        (('quote d) (lambda (e) d))
        (('global g) (lambda (e) (symbol-value g)))
        (('prim op . args) (%gen-primitive op (%gen-all args vars)))
        (('call f . args) (%gen-call (%gen f vars) (%gen-all args vars)))
        (('if a b c)
         (let ((a (%gen a vars)) (b (%gen b vars)) (c (%gen c vars)))
           (lambda (e) (if (a e) (b e) (c e)))))
        (('let bindings body)
         (%gen-let (%gen-all (map cadr bindings) vars)
                   (%gen body (append-reverse (map car bindings) vars))))
        (('lambda name params rest? body source)
         (%gen-lambda (length params) rest? (%gen body (append-reverse params (cons #f vars)))
                      (make-evaluated (%description-of name source))))
        (('letrec bindings body)
         (let ((vars (append-reverse (map car bindings) vars)))
           (%gen-letrec (%gen-all (map cadr bindings) vars) (%gen body vars))))
        (('begin . l) (%gen-begin (%gen-all l vars)))
        (('set-local! x v)
         (let ((i (%variable-index x vars)) (v (%gen v vars)))
           (lambda (e) (let ((value (v e))) (set-car! (list-tail e i) value)))))
        (('set-global! g v)
         (let ((v (%gen v vars))) (lambda (e) (set-symbol-value! g (v e)))))
        (('specialized x) (%gen x vars))
        (('hint . l) (%gen (last l) vars))
        (_ (error "eval-core: not a core expression:" x)))))

(define (%gen-all l vars) (map (lambda (x) (%gen x vars)) l))

;;; ---------------------------------------------------------------- Variables

(define (%variable-index x vars)
  (let loop ((l vars) (i 0))
    (cond ((null? l) (error "eval-core: variable out of scope:" x))
          ((eq? (car l) x) i)
          (else (loop (cdr l) (+ i 1))))))

(define (%gen-local i)
  (case i
    ((0) (lambda (e) (car e)))
    ((1) (lambda (e) (car (cdr e))))
    ((2) (lambda (e) (car (cdr (cdr e)))))
    ((3) (lambda (e) (car (cdr (cdr (cdr e))))))
    (else
     (let ((i (- i 4)))
       (lambda (e) (car (list-tail (cdr (cdr (cdr (cdr e)))) i)))))))

;;; ---------------------------------------------------------------- Sequences and bindings

(define (%gen-begin l)
  (let ((first (car l)))
    (if (null? (cdr l))
        first
        (let ((rest (%gen-begin (cdr l))))
          (lambda (e) (first e) (rest e))))))

;; Evaluate the expressions of l in environment e, and push the values on env.
(define (%push-values l e env)
  (if (null? l) env (%push-values (cdr l) e (cons ((car l) e) env))))

(define (%gen-let inits body)
  (if (and (pair? inits) (null? (cdr inits)))
      (let ((init (car inits)))
        (lambda (e) (body (cons (init e) e))))
      (lambda (e) (body (%push-values inits e e)))))

;; Push a void for each variable, then replace them in order.
(define (%gen-letrec inits body)
  (let ((n (length inits)))
    (lambda (e)
      (let loop ((k n) (new e))
        (if (> k 0)
            (loop (- k 1) (cons (void) new))
            (begin
              (let set ((l inits) (i (- n 1)))
                (when (pair? l)
                  (let ((value ((car l) new))) (set-car! (list-tail new i) value))
                  (set (cdr l) (- i 1))))
              (body new)))))))

;;; ---------------------------------------------------------------- Procedures

;; source: the lambda expression, with its position before it if that is known;
;; or #f.
(define (%description-of name source)
  (let* ((position (if (and (pair? source) (or (string? (car source)) (not (car source)))) (car source) #f))
         (form (if (and (pair? source) (not (eq? (car source) 'lambda))) (cdr source) source)))
    (vector name (if (pair? form) (cadr form) '()) '() position form)))

;; For debuggers, the description of a procedure (see debug.scm) is part of the
;; environment of its body, below the parameters.
(define-record evaluated info)

;; n parameters, the last of which receives a list if rest? is true. With a
;; fixed, small number of them, the system checks argument counts for us.
(define (%gen-lambda n rest? body d)
  (define (general e)
    (define (f . args)
      (let loop ((l args) (k n) (new (cons d e)))
        (cond ((and rest? (= k 1)) (body (cons l new)))
              ((and (pair? l) (> k 0)) (loop (cdr l) (- k 1) (cons (car l) new)))
              ((and (null? l) (= k 0)) (body new))
              (else (%trap 'arity f (length args))))))
    f)
  (case (if rest? -1 n)
    ((0) (lambda (e) (lambda () (body (cons d e)))))
    ((1) (lambda (e) (lambda (a) (body (cons a (cons d e))))))
    ((2) (lambda (e) (lambda (a b) (body (cons b (cons a (cons d e)))))))
    ((3) (lambda (e) (lambda (a b c) (body (cons c (cons b (cons a (cons d e))))))))
    ((4) (lambda (e) (lambda (a b c z) (body (cons z (cons c (cons b (cons a (cons d e)))))))))
    (else general)))

(define (%gen-call f args)
  (match args
    (() (lambda (e) ((f e))))
    ((a) (lambda (e) ((f e) (a e))))
    ((a b) (lambda (e) ((f e) (a e) (b e))))
    ((a b c) (lambda (e) ((f e) (a e) (b e) (c e))))
    ((a b c d) (lambda (e) ((f e) (a e) (b e) (c e) (d e))))
    (_ (lambda (e)
         (let ((f (f e))) (apply f (%values args e)))))))

(define (%values l e)
  (if (null? l) '() (let ((x ((car l) e))) (cons x (%values (cdr l) e)))))

;;; ---------------------------------------------------------------- Primitives

;; The generator of a primitive takes the converted arguments. Having the
;; operation itself in the code, rather than a procedure to call, matters: this
;; is most of what programs do. (It is a `case', and no table, for the sake of partial
;; evaluation: that can follow it for a known operation.)
(define-macro (%primitive-generators op . groups)
  ;; group: ((parameter ...) op ...)
  `(case ,op
     ,@(append-map
        (lambda (group)
          (let ((params (car group)))
            (map (lambda (op)
                   `((,op) (lambda ,params (lambda (e) (,op ,@(map (lambda (p) (list p 'e)) params))))))
                 (cdr group))))
        groups)
     (else #f)))

(define (%primitive-generator op)        ; or #f
  (%primitive-generators op
   (() void eof-object %dynamic)
   ((a) car cdr pair? null? fixnum? flonum? char? symbol? string? vector? procedure? record?
        fixnum->flonum flonum->fixnum flsqrt flfloor flonum-high flonum-low
        char->integer integer->char string-length vector-length
        symbol-value symbol-bound? symbol-name symbol-hash %set-dynamic!)
   ((a b) cons set-car! set-cdr! eq? + - * / = < > <= >= quotient remainder
          bitwise-and bitwise-or bitwise-xor shift-left shift-right wrap+ wrap- wrap*
          make-flonum byte-ref vector-ref set-symbol-value! %record? %record-ref)
   ((a b c) byte-set! vector-set! %record-set!)))

;; Make op an operation that calls the procedure f. For the REPL, whose users can
;; add operations written in C.
(define %added-primitives (make-table))
(define (%add-primitive! op f)
  (table-set! %added-primitives op (lambda args (%gen-call (lambda (e) f) args))))

(define (%gen-primitive op args)
  (cond ((%primitive-generator op) => (lambda (generator) (apply generator args)))
        ((eq? op '%negate) (let ((x (cadr args))) (lambda (e) (- (x e)))))
        ((eq? op 'vector) (lambda (e) (%list->vector (%values args e))))
        ((eq? op '%record) (lambda (e) (apply %record (%values args e))))
        ((table-ref %added-primitives op #f) => (lambda (generator) (apply generator args)))
        (else (error "eval-core: unknown primitive:" op))))
