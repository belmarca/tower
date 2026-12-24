;; The optimizer: core -> core, for the whole program at once.
;;
;; One simplification pass per global, on demand from the main program, so that
;; unused library code costs nothing. It does the few things that matter:
;; inlining, copy and constant propagation, folding, and dropping dead code.

;; ---- Globals ------------------------------------------------------------------------

(define-record global
  name
  value       ; core expression, simplified once state is done
  defs sets   ; how many (define g ...) and (set! g ...) in the program
  state       ; new, busy, done
  used)       ; reached from the main program

(define globals (make-table))
(define (global-info name)
  (or (table-ref globals name #f)
      (let ((g (make-global name #f 0 0 'new #f)))
        (table-set! globals name g)
        g)))

;; Defined exactly once and never assigned: its value is known.
(define (global-fixed? g) (and (= (global-defs g) 1) (= (global-sets g) 0)))
(define (lambda-form? x) (and (pair? x) (eq? (car x) 'lambda)))
(define (global-procedure? g) (and (global-fixed? g) (lambda-form? (global-value g))))

(define (constant? x) (and (pair? x) (eq? (car x) 'quote)))
;; A constant that may be duplicated: no identity to preserve, no space used.
(define (small-constant? x)
  (and (constant? x)
       (let ((d (cadr x)))
         (not (or (pair? d) (string? d) (vector? d))))))

;; ---- Walking ---------------------------------------------------------------------------

;; Rebuild a core form with f applied to each direct subexpression.
(define (map-core f x)
  (cond ((not (pair? x)) x)
        (else
         (case (car x)
           ((quote global) x)
           ((set-local! set-global!) (list (car x) (cadr x) (f (caddr x))))
           ((let letrec)
            (let ((bindings (map (lambda (b) (list (car b) (f (cadr b)))) (cadr x))))
              (list (car x) bindings (f (caddr x)))))
           ((lambda)
            (match x (('lambda name params rest? body source)
                      (list 'lambda name params rest? (f body) source))))
           ((prim) (cons 'prim (cons (cadr x) (map f (cddr x)))))
           (else (cons (car x) (map f (cdr x))))))))      ; if begin call

(define (for-each-core f x)
  (if (pair? x)
      (case (car x)
        ((quote global) #f)
        ((set-local! set-global!) (f (caddr x)))
        ((let letrec) (for-each (lambda (b) (f (cadr b))) (cadr x)) (f (caddr x)))
        ((lambda) (f (list-ref x 4)))
        ((prim) (for-each f (cddr x)))
        (else (for-each f (cdr x))))))

;; Is there a subexpression (not looking inside `quote`) satisfying p?
(define (core-any? p x)
  (let loop ((x x))
    (or (p x)
        (and (pair? x)
             (case (car x)
               ((quote global) #f)
               ((set-local! set-global!) (loop (caddr x)))
               ((let letrec) (or (any? (lambda (b) (loop (cadr b))) (cadr x)) (loop (caddr x))))
               ((lambda) (loop (list-ref x 4)))
               ((prim) (any? loop (cddr x)))
               (else (any? loop (cdr x))))))))

(define (any? p l) (and (pair? l) (or (p (car l)) (any? p (cdr l)))))
(define (every? p l) (or (null? l) (and (p (car l)) (every? p (cdr l)))))

(define (mentions? x vars) (core-any? (lambda (e) (and (record? e) (memq e vars))) x))

;; ---- Untangling letrec --------------------------------------------------------------------

;; Bodies with internal definitions arrive as one big letrec*. Split it so that
;; afterwards `letrec` binds only lambdas and everything else is a `let`.
(define (untangle x)
  (let ((x (map-core untangle x)))
    (if (and (pair? x) (eq? (car x) 'letrec))
        (untangle-letrec (cadr x) (caddr x))
        x)))

(define (untangle-letrec bindings body)
  (let ((lambdas (filter (lambda (b) (lambda-form? (cadr b))) bindings))
        (value (find (lambda (b) (not (lambda-form? (cadr b)))) bindings)))
    (cond ((null? bindings) body)
          ((not value) (list 'letrec bindings body))
          (else
           ;; `value` must be computed now. Bind first the lambdas it needs.
           (let* ((needed (lambdas-needed (list value) lambdas))
                  (rest (filter (lambda (b) (not (or (eq? b value) (memq b needed)))) bindings))
                  (pending (cons (car value)
                                 (map car (filter (lambda (b) (not (lambda-form? (cadr b)))) rest))))
                  (early (filter (lambda (v) (or (mentions? (cadr value) (list v))
                                                 (any? (lambda (b) (mentions? (cadr b) (list v))) needed)))
                                 pending)))
             (if (null? early)
                 (let ((inner (list 'let (list value) (untangle-letrec rest body))))
                   (if (null? needed) inner (list 'letrec needed inner)))
                 ;; Something refers to a variable before it has a value: make
                 ;; those variables assigned ones.
                 (list 'let (map (lambda (v) (list v void-constant)) early)
                       (untangle-letrec
                        (map (lambda (b) (if (memq (car b) early)
                                             (list (new-var 'ignored) (list 'set-local! (car b) (cadr b)))
                                             b))
                             bindings)
                        body))))))))

;; The lambdas mentioned, directly or not, by the given bindings.
(define (lambdas-needed from lambdas)
  (let loop ((found '()) (work from))
    (if (null? work)
        (filter (lambda (b) (memq b found)) lambdas)
        (let ((new (filter (lambda (l) (and (not (memq l found)) (mentions? (cadr (car work)) (list (car l)))))
                           lambdas)))
          (loop (append new found) (append new (cdr work)))))))

(define (find p l) (and (pair? l) (if (p (car l)) (car l) (find p (cdr l)))))

;; ---- Counting references ----------------------------------------------------------------------

;; Sets var-refs and var-sets, and var-info to the number of plain calls.
(define (count! x)
  (cond ((record? x) (set-var-refs! x (+ (var-refs x) 1)))
        ((pair? x)
         (case (car x)
           ((let letrec) (for-each (lambda (b) (reset-counts! (car b))) (cadr x)))
           ((lambda) (for-each reset-counts! (list-ref x 2)))
           ((set-local!) (set-var-sets! (cadr x) (+ (var-sets (cadr x)) 1)))
           ((call)
            (let ((f (cadr x)))
              (if (record? f) (set-var-info! f (+ (or (var-info f) 0) 1))))))
         (for-each-core count! x))))

(define (reset-counts! v)
  (set-var-refs! v 0) (set-var-sets! v 0) (set-var-info! v 0) (set-var-value! v #f))

;; ---- Simplification ------------------------------------------------------------------------------

(define inline-limit 14)

;; During this pass (var-value v) is #f, or an atom to replace v by, or
;; (inline . lambda) for a procedure called from just one place.

(define (simplify x)
  (cond ((record? x)
         (let ((v (var-value x)))
           (if v v x)))
        (else
         (case (car x)
           ((quote) x)
           ((global)
            (let ((g (global-info (cadr x))))
              (if (and (global-fixed? g) (small-constant? (global-value g))) (global-value g) x)))
           ((if) (simplify-if (simplify (cadr x)) (caddr x) (cadddr x)))
           ((begin) (simplify-begin (cdr x)))
           ((let)
            (let loop ((b (cadr x)) (kept '()))
              (if (null? b)
                  (finish-let kept (simplify (caddr x)))
                  (loop (cdr b) (bind-variable (caar b) (cadar b) #f kept)))))
           ((letrec)
            (let* ((live (filter (lambda (b) (> (var-refs (car b)) 0)) (cadr x)))
                   (once (filter (lambda (b) (single-call? (car b) (cadr b))) live)))
              ;; A lone procedure that does not call itself is just a let.
              (if (and (pair? once) (null? (cdr live))
                       (not (mentions? (cadr (car once)) (list (caar once)))))
                  (begin (set-var-value! (caar once) (cons 'inline (cadar once)))
                         (simplify (caddr x)))
                  (let ((bindings (map (lambda (b) (list (car b) (simplify (cadr b)))) live)))
                    (if (null? bindings)
                        (simplify (caddr x))
                        (list 'letrec bindings (simplify (caddr x))))))))
           ((prim) (simplify-prim (cadr x) (map simplify (cddr x))))
           ((call) (simplify-call (cadr x) (map simplify (cddr x))))
           (else (map-core simplify x))))))

;; Decide what to do with `v`, bound to e. Returns the bindings to keep, latest first.
(define (bind-variable v e simplified? kept)
  (if (and (not simplified?) (single-call? v e))
      (begin (set-var-value! v (cons 'inline e)) kept)
      (let ((e (if simplified? e (simplify e))))
        (cond ((and (= (var-sets v) 0)
                    (or (small-constant? e)
                        (and (record? e) (= (var-sets e) 0))
                        (and (pair? e) (eq? (car e) 'global) (global-procedure? (global-info (cadr e))))))
               (set-var-value! v e)
               kept)
              ((and (= (var-refs v) 0) (= (var-sets v) 0) (droppable? e)) kept)
              (else (cons (list v e) kept))))))

(define (finish-let kept body)
  ;; One variable per let from here on, which also fixes the order.
  (fold-left (lambda (body b) (list 'let (list b) body)) body kept))

(define (single-call? v e)
  (and (lambda-form? e) (= (var-refs v) 1) (= (var-sets v) 0) (eqv-fixnum? (var-info v) 1)
       (not (list-ref e 3))))
(define (eqv-fixnum? a b) (and (fixnum? a) (= a b)))

(define (droppable? x)
  (or (record? x)
      (case (car x)
        ((quote lambda) #t)
        ((global) (global-fixed? (global-info (cadr x))))
        ((prim) (and (op-droppable? (cadr x)) (every? droppable? (cddr x))))
        (else #f))))

(define (simplify-if test a b)
  (cond ((constant? test) (simplify (if (cadr test) a b)))
        (else (list 'if test (simplify a) (simplify b)))))

(define (simplify-begin l)
  (let loop ((l l) (kept '()))
    (let ((e (simplify (car l))))
      (cond ((null? (cdr l)) (make-begin (reverse (cons e kept))))
            ((droppable? e) (loop (cdr l) kept))
            (else (loop (cdr l) (cons e kept)))))))

(define (simplify-call f args)
  (cond ((record? f)
         (let ((v (var-value f)))
           (cond ((not v) (cons 'call (cons f args)))
                 ((and (pair? v) (eq? (car v) 'inline))
                  (let ((e (cdr v)))
                    (if (= (length args) (length (caddr e)))
                        (apply-lambda e args)
                        (cons 'call (cons (simplify e) args)))))
                 (else (simplify-call v args)))))
        ((and (lambda-form? f) (not (list-ref f 3)) (= (length args) (length (caddr f))))
         (apply-lambda f args))
        ((eq? (car f) 'global)
         (let ((g (global-info (cadr f))))
           (cond ((and (global-procedure? g) (not (eq? (global-state g) 'busy)))
                  (simplify-global! g)
                  (let ((e (global-value g)))
                    (if (and (not (list-ref e 3))
                             (= (length args) (length (caddr e)))
                             (small? e))
                        (apply-lambda (copy-core e) args)
                        (cons 'call (cons f args)))))
                 (else (cons 'call (cons (simplify f) args))))))
        (else (cons 'call (cons (simplify f) args)))))

;; ((lambda (x ...) body) arg ...) with simplified args
(define (apply-lambda e args)
  (let loop ((params (caddr e)) (args args) (kept '()))
    (if (null? params)
        (finish-let kept (simplify (list-ref e 4)))
        (loop (cdr params) (cdr args)
              (bind-variable (car params) (car args) #t kept)))))

;; Worth inlining: small, and neither creates closures nor loops.
(define (small? e)
  (let ((budget inline-limit))
    (not (core-any? (lambda (x)
                      (set! budget (- budget 1))
                      (or (< budget 0)
                          (and (pair? x) (or (memq (car x) '(letrec))
                                             (and (eq? (car x) 'lambda) (not (eq? x e)))))))
                    e))))

;; A copy with fresh variables. Counts are copied along.
(define (copy-core x)
  (define (fresh! v)
    (let ((n (copy-var v)))
      (set-var-refs! n (var-refs v)) (set-var-sets! n (var-sets v)) (set-var-info! n (var-info v))
      (set-var-type! v n)))              ; var-type is free until types.scm
  (define (renamed v) (or (var-type v) v))
  (let copy ((x x))
    (cond ((record? x) (renamed x))
          (else
           (case (car x)
             ((set-local!) (list 'set-local! (renamed (cadr x)) (copy (caddr x))))
             ((let letrec)
              (for-each (lambda (b) (fresh! (car b))) (cadr x))
              (list (car x) (map (lambda (b) (list (renamed (car b)) (copy (cadr b)))) (cadr x))
                    (copy (caddr x))))
             ((lambda)
              (for-each fresh! (caddr x))
              (list 'lambda (cadr x) (map renamed (caddr x)) (list-ref x 3) (copy (list-ref x 4)) (list-ref x 5)))
             (else (map-core copy x)))))))

;; ---- Folding --------------------------------------------------------------------------------------

(define (small-fixnum? x) (and (fixnum? x) (< -536870912 x 536870912)))

(define (simplify-prim op args)
  (let ((folded (and (every? constant? args) (fold-constants op (map cadr args)))))
    (if folded folded (cons 'prim (cons op args)))))

;; Returns a quote form, or #f if op cannot be evaluated now.
(define (fold-constants op l)
  (define (bool x) (if x ''#t ''#f))
  (let ((n (length l)))
    (cond ((and (= n 2) (small-fixnum? (car l)) (small-fixnum? (cadr l)))
           (let ((a (car l)) (b (cadr l)))
             (case op
               ((+) (list 'quote (+ a b)))
               ((-) (list 'quote (- a b)))
               ((*) (list 'quote (* a b)))
               ((= eq?) (bool (= a b)))
               ((<) (bool (< a b)))
               ((>) (bool (> a b)))
               ((<=) (bool (<= a b)))
               ((>=) (bool (>= a b)))
               ((bitwise-and) (list 'quote (bitwise-and a b)))
               ((bitwise-or) (list 'quote (bitwise-or a b)))
               (else #f))))
          ((and (= n 2) (eq? op '-) (eq? (car l) 0) (flonum? (cadr l)))    ; -1.5 is (- 1.5)
           (list 'quote (- 0 (cadr l))))
          ((= n 1)
           (let ((a (car l)))
             (case op
               ((null?) (bool (null? a)))
               ((pair?) (bool (pair? a)))
               ((fixnum?) (bool (fixnum? a)))
               ((flonum?) (bool (flonum? a)))
               ((symbol?) (bool (symbol? a)))
               ((string?) (bool (string? a)))
               ((char->integer) (and (char? a) (list 'quote (char->integer a))))
               ((integer->char) (and (fixnum? a) (<= 0 a 1114111) (list 'quote (integer->char a))))
               ((fixnum->flonum) (and (small-fixnum? a) (list 'quote (fixnum->flonum a))))
               (else #f))))
          (else #f))))

;; ---- The whole program ------------------------------------------------------------------------------

(define (simplify-global! g)
  (if (eq? (global-state g) 'new)
      (begin
        (set-global-state! g 'busy)
        (set-global-value! g (simplify-top (global-value g)))
        (set-global-state! g 'done))))

(define (simplify-top x)
  (count! x)
  (simplify x))

;; items: (define g e) and expressions, in order. `library` holds the items of
;; library files, whose definitions are dropped when unused (their
;; initializers must not have effects that matter).
;;
;; Returns the list of items the program needs, in order.
(define (optimize library program roots)
  (define (register! item)
    (if (and (pair? item) (eq? (car item) 'define))
        (let ((g (global-info (cadr item))) (e (untangle (caddr item))))
          (set-global-defs! g (+ (global-defs g) 1))
          (set-global-value! g e)
          (count-assignments! e)
          (list 'define (cadr item) e))
        (let ((e (untangle item)))
          (count-assignments! e)
          e)))
  (define (simplify-item item)
    (if (and (pair? item) (eq? (car item) 'define))
        (let ((g (global-info (cadr item))))
          (if (global-fixed? g)
              (begin (simplify-global! g) (list 'define (cadr item) (global-value g)))
              (list 'define (cadr item) (simplify-top (caddr item)))))
        (simplify-top item)))
  (let* ((library (map register! library))
         (program (map simplify-item (map register! program)))
         (table (make-table)))
    ;; Library definitions by name. If there are several, all are needed.
    (for-each (lambda (item)
                (if (eq? (car item) 'define)
                    (table-set! table (cadr item) (cons item (table-ref table (cadr item) '())))))
              library)
    (let ((kept (make-table)))            ; name -> simplified items
      (define (visit x)
        (if (pair? x)
            (begin
              (if (memq (car x) '(global set-global!)) (need (cadr x)))
              (for-each-core visit x))))
      (define (need name)
        (let ((g (global-info name)))
          (if (not (global-used g))
              (begin
                (set-global-used! g #t)
                (let ((items (map simplify-item (reverse (table-ref table name '())))))
                  (table-set! kept name items)
                  (for-each (lambda (i) (visit (caddr i))) items))))))
      (for-each need roots)
      (for-each (lambda (item)
                  (if (eq? (car item) 'define) (set-global-used! (global-info (cadr item)) #t)))
                program)
      (for-each (lambda (item) (visit (if (eq? (car item) 'define) (caddr item) item))) program)
      ;; Library items in their original order: definitions that are needed,
      ;; and never expressions, which library files must not contain.
      (append
       (append-map (lambda (item)
                     (if (eq? (car item) 'define)
                         (let ((items (table-ref kept (cadr item) '())))
                           (if (null? items) '()
                               (begin (table-set! kept (cadr item) (cdr items)) (list (car items)))))
                         '()))
                   library)
       program))))

(define (count-assignments! x)
  (if (pair? x)
      (begin
        (if (eq? (car x) 'set-global!)
            (let ((g (global-info (cadr x)))) (set-global-sets! g (+ (global-sets g) 1))))
        (for-each-core count-assignments! x))))
