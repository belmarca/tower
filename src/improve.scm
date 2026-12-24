;; Improving the IR, one procedure at a time. Three passes:
;;
;;   clean       inline join points used once, unroll loops that never loop
;;   specialize  infer types along every path, drop checks that cannot fail
;;   sweep       drop operations whose result is not used

;; ---- 1. Clean ----------------------------------------------------------------------------

;; (var-type v) is the atom replacing v, if any.
(define (resolve a) (if (record? a) (or (var-type a) a) a))
(define (forget! v) (set-var-type! v #f))

(define (map-atoms f s)
  (cond ((record? s) (f s))
        (else
         (case (car s)
           ((quote proc free self global %global) s)
           ((set-global! closure) (cons (car s) (cons (cadr s) (map f (cddr s)))))
           ((closure-set!) (list 'closure-set! (f (cadr s)) (caddr s) (f (cadddr s))))
           ((known) (cons 'known (cons (cadr s) (map f (cddr s)))))
           (else (cons (car s) (map f (cdr s))))))))

(define (clean t)
  (case (car t)
    ((let) (forget! (cadr t)) (list 'let (cadr t) (map-atoms resolve (caddr t)) (clean (cadddr t))))
    ((do) (list 'do (map-atoms resolve (cadr t)) (clean (caddr t))))
    ((call) (forget! (cadr t))
            (list 'call (cadr t) (map-atoms resolve (caddr t)) (map resolve (cadddr t)) (clean (list-ref t 4))))
    ((tail) (list 'tail (map-atoms resolve (cadr t)) (map resolve (caddr t))))
    ((return tail-apply return-to) (cons (car t) (map resolve (cdr t))))
    ((if) (let* ((s (map-atoms resolve (cadr t))) (a (clean (caddr t)))) (list 'if s a (clean (cadddr t)))))
    ((join)
     (match t
       ((_ j params after body)
        (cond ((or (<= (label-uses j) 1) (trivial? after))
               (set-label-info! j (cons params after))
               (clean body))
              (else
               (for-each forget! params)
               (let ((body (clean body)))
                 (list 'join j params (clean after) body)))))))
    ((loop)
     (match t
       ((_ l params inits body)
        (let ((inits (map resolve inits)))
          (if (= (label-uses l) 0)
              (begin (for-each set-var-type! params inits) (clean body))
              (begin (for-each forget! params) (list 'loop l params inits (clean body))))))))
    ((goto)
     (let ((inline (label-info (cadr t))) (args (map resolve (cddr t))))
       (if inline
           (begin (for-each set-var-type! (car inline) args) (clean (cdr inline)))
           (cons 'goto (cons (cadr t) args)))))))

;; Cheaper to repeat than to jump to.
(define (trivial? t)
  (case (car t)
    ((return) #t)
    ((goto) (let ((inline (label-info (cadr t)))) (or (not inline) (trivial? (cdr inline)))))
    (else #f)))

;; ---- 2. Specialize -------------------------------------------------------------------------

;; Types: any, num (fix or flo), fix flo pair null string vector symbol char
;; bool closure record. During this pass (var-type v) is what is known about v
;; at the current point; `trail` lets us undo it when leaving a branch.
;;
;; A global that never changes is represented by a variable of its own: its type
;; is `bound` once its value has been read. The same variable also serves as the
;; type of the records whose descriptor is the value of this global.

(define global-variables (make-table))
(define (global-variable name)
  (or (table-ref global-variables name #f)
      (let ((v (new-var name)))
        (table-set! global-variables name v)
        v)))
(define (record-type? type) (or (eq? type 'record) (var? type)))

(define trail '())
(define (learn! a type)
  (if (record? a)
      (let ((old (var-type a)))
        (if (not (and old (type-fits? old type)))
            (begin (set! trail (cons (cons a old) trail))
                   (set-var-type! a type))))))
(define (undo-to! mark)
  (if (not (eq? trail mark))
      (begin (set-var-type! (caar trail) (cdar trail))
             (set! trail (cdr trail))
             (undo-to! mark))))

(define (type-of a)
  (cond ((record? a) (or (var-type a) 'any))
        ((eq? (car a) 'proc) 'closure)
        (else
         (let ((d (cadr a)))
           (cond ((fixnum? d) 'fix) ((flonum? d) 'flo) ((pair? d) 'pair) ((null? d) 'null)
                 ((string? d) 'string) ((symbol? d) 'symbol) ((char? d) 'char) ((vector? d) 'vector)
                 ((or (eq? d #t) (eq? d #f)) 'bool) (else 'any))))))

(define (type-join a b)
  (cond ((eq? a b) a) ((not a) b) ((not b) a)
        ((and (memq a '(fix flo num)) (memq b '(fix flo num))) 'num)
        ((and (record-type? a) (record-type? b)) 'record)
        (else 'any)))

(define (type-fits? type wanted)
  (or (eq? wanted 'any) (eq? type wanted) (and (eq? wanted 'num) (memq type '(fix flo)))
      (and (eq? wanted 'record) (var? type))))

;; Operations that check their operands: the types they need, and the variant
;; that does not check.
(define checked-operations
  (let ((t (make-table)))
    (for-each (lambda (e) (table-set! t (car e) (cdr e)))
      '((car (pair) %car) (cdr (pair) %cdr)
        (set-car! (pair any) %set-car!) (set-cdr! (pair any) %set-cdr!)
        (quotient (fix fix) #f) (remainder (fix fix) #f)
        (bitwise-and (fix fix) %fxand) (bitwise-or (fix fix) %fxor) (bitwise-xor (fix fix) %fxxor)
        (shift-left (fix fix) #f) (shift-right (fix fix) #f)
        (wrap+ (fix fix) #f) (wrap- (fix fix) #f) (wrap* (fix fix) #f)
        (fixnum->flonum (fix) #f) (flonum->fixnum (flo) #f) (flsqrt (flo) #f) (flfloor (flo) #f)
        (flonum-high (flo) #f) (flonum-low (flo) #f) (make-flonum (fix fix) #f)
        (char->integer (char) #f) (integer->char (fix) #f)
        (string-length (string) %string-length)
        (byte-ref (string fix) %byte-ref) (byte-set! (string fix fix) %byte-set!)
        (vector-length (vector) %vector-length)
        (vector-ref (vector fix) %vector-ref) (vector-set! (vector fix any) %vector-set!)
        (symbol-value (symbol) #f) (set-symbol-value! (symbol any) #f) (symbol-bound? (symbol) #f)
        (symbol-name (symbol) #f) (symbol-hash (symbol) #f)))
    t))

(define arithmetic-variants
  '((+ %fx+ %fl+) (- %fx- %fl-) (* %fx* %fl*) (/ #f %fl/)
    (= %fx= %fl=) (< %fx< %fl<) (> %fx> %fl>) (<= %fx<= %fl<=) (>= %fx>= %fl>=)))

(define type-tests
  '((pair? . pair) (null? . null) (fixnum? . fix) (flonum? . flo) (char? . char) (symbol? . symbol)
    (string? . string) (vector? . vector) (procedure? . closure) (record? . record)))

;; Returns the improved operation, learns what its success implies, and leaves
;; the type of its result here:
(define result-type 'any)

(define (specialize-op s)
  (define (result! type s) (set! result-type type) s)
  (if (atom? s) (result! (type-of s) s)
      (let ((op (car s)))
        (cond ((assq op arithmetic-variants) => (lambda (v) (specialize-arithmetic s (cadr v) (caddr v))))
              ((and (assq op type-tests) (decided? (type-of (cadr s)) (cdr (assq op type-tests))))
               => (lambda (d) (result! 'bool (list 'quote (eq? d 'yes)))))
              ((table-ref checked-operations op #f) =>
               (lambda (e)
                 (let* ((args (cdr s)) (wanted (car e))
                        (proven? (every-pair? (lambda (a w) (type-fits? (type-of a) w)) args wanted)))
                   (for-each learn! args wanted)
                   (result! (primitive-result (primitive op))
                            (if (and proven? (cadr e)) (cons (cadr e) args) s)))))
              ((eq? op '%record?)
               (let ((wanted (descriptor (caddr s))) (type (type-of (cadr s))))
                 (result! 'bool (if (and wanted (eq? type wanted)) ''#t s))))
              ((eq? op '%record) (result! (or (descriptor (cadr s)) 'record) s))
              ((and (eq? op 'global) (global-fixed? (global-info (cadr s))))
               (let ((known? (eq? (type-of (global-variable (cadr s))) 'bound)))
                 (learn! (global-variable (cadr s)) 'bound)
                 (result! 'any (if known? (list '%global (cadr s)) s))))
              ((memq op '(closure self)) (result! 'closure s))
              ((primitive op) => (lambda (p) (result! (primitive-result p) s)))
              (else (result! 'any s))))))

;; If atom a is the value of a global that never changes, the variable standing for that global.
(define (descriptor a) (and (record? a) (var-value a)))

(define (every-pair? p a b) (or (null? a) (and (p (car a) (car b)) (every-pair? p (cdr a) (cdr b)))))

;; Does something of this type satisfy the test? yes, no, or #f: unknown.
(define (decided? type tested)
  (cond ((eq? type 'any) #f)
        ((or (eq? type tested) (and (eq? tested 'record) (var? type))) 'yes)
        ((and (eq? type 'num) (memq tested '(fix flo))) #f)
        (else 'no)))

(define (specialize-arithmetic s fix-op flo-op)
  (let* ((test? (op-flag? (car s) 'test))
         (a (cadr s)) (b (caddr s)) (ta (type-of a)) (tb (type-of b)))
    (define (done type s) (set! result-type (if test? 'bool type)) s)
    (cond ((and (eq? ta 'fix) (eq? tb 'fix))
           (done (if fix-op 'fix 'num) (if fix-op (list fix-op a b) s)))
          ((and (eq? ta 'flo) (eq? tb 'flo)) (done 'flo (list flo-op a b)))
          ((and (eq? ta 'flo) (pair? b) (eq? tb 'fix)) (done 'flo (list flo-op a (flonum-constant b))))
          ((and (eq? tb 'flo) (pair? a) (eq? ta 'fix)) (done 'flo (list flo-op (flonum-constant a) b)))
          (else
           (learn! a 'num) (learn! b 'num)
           (done (if (or (eq? ta 'flo) (eq? tb 'flo)) 'flo 'num) s)))))

(define (flonum-constant a) (list 'quote (+ 0.0 (cadr a))))

;; Variables defined with type flo are marked in var-info for the back ends.
(define (define-type! v type)
  (if v (begin (set-var-type! v type) (set-var-info! v (eq? type 'flo)) (set-var-value! v #f))))

(define (specialize t)
  (case (car t)
    ((let) (let ((s (specialize-op (caddr t))))
             (define-type! (cadr t) result-type)
             (if (and (pair? s) (memq (car s) '(global %global)) (global-fixed? (global-info (cadr s))))
                 (set-var-value! (cadr t) (global-variable (cadr s))))
             (list 'let (cadr t) s (specialize (cadddr t)))))
    ((do) (let ((s (specialize-op (cadr t)))) (list 'do s (specialize (caddr t)))))
    ((call) (define-type! (cadr t) 'any)
            (list 'call (cadr t) (caddr t) (cadddr t) (specialize (list-ref t 4))))
    ((if)
     (let ((s (specialize-op (cadr t))))
       (cond ((and (pair? s) (eq? (car s) 'quote)) (specialize (if (cadr s) (caddr t) (cadddr t))))
             (else
              (let ((mark trail))
                (if (pair? s)
                    (let ((test (assq (car s) type-tests)))
                      (cond (test (learn! (cadr s) (cdr test)))
                            ((eq? (car s) '%record?) (learn! (cadr s) (or (descriptor (caddr s)) 'record))))))
                (let ((a (specialize (caddr t))))
                  (undo-to! mark)
                  (let ((b (specialize (cadddr t))))
                    (undo-to! mark)
                    (list 'if s a b))))))))
    ((goto)
     (let ((l (cadr t)))
       (set-label-info! l (map type-join (label-info l) (map type-of (cddr t))))
       t))
    ((join)
     (match t
       ((_ j params after body)
        (set-label-info! j (map (lambda (p) #f) params))
        (let* ((mark trail) (body (specialize body)))
          (undo-to! mark)
          (for-each (lambda (p type) (define-type! p (or type 'any))) params (label-info j))
          (list 'join j params (specialize after) body)))))
    ((loop)
     (match t
       ((_ l params inits body)
        ;; Assume the types of the initial values; widen until the jumps back agree.
        (let try ((types (map type-of inits)))
          (for-each define-type! params types)
          (set-label-info! l types)
          (let* ((mark trail) (new (specialize body)))
            (undo-to! mark)
            (let ((found (label-info l)))
              (if (every-pair? eq? found types)
                  (list 'loop l params inits new)
                  (try found))))))))
    (else t)))

;; Is this atom held as a double? Arithmetic with one of them is done on doubles.
(define (double-atom? a)
  (if (record? a) (var-info a) (flonum? (cadr a))))
(define (arithmetic? op) (and (assq op arithmetic-variants) #t))
(define flonum-ops (map caddr arithmetic-variants))
(define (flonum-op? op) (memq op flonum-ops))

;; ---- 3. Sweep ---------------------------------------------------------------------------------

;; From the end backwards, so that when we reach a binding we have seen all its uses.
;; var-sets counts those that need the value as a word. When a number is only
;; ever used as a double, it can be one from the start.
(define (sweep t)
  (define (use! a)
    (if (record? a) (set-var-sets! a (+ (var-sets a) 1)))
    (use-double! a))
  (define (use-double! a) (if (record? a) (set-var-refs! a (+ (var-refs a) 1))) a)
  (define (used s)
    (map-atoms (if (and (pair? s) (or (flonum-op? (car s))
                                      (and (arithmetic? (car s)) (any double-atom? (cdr s)))))
                   use-double! use!)
               s))
  (define (fresh! v) (if v (begin (set-var-refs! v 0) (set-var-sets! v 0))))
  (define (droppable-op? s) (or (atom? s) (memq (car s) '(free self %global closure cell cell-ref)) (op-droppable? (car s))))
  (let walk ((t t))
    (case (car t)
      ((let)
       (let ((v (cadr t)) (s (caddr t)))
         (fresh! v)
         (let ((rest (walk (cadddr t))))
           (cond ((> (var-refs v) 0)
                  (if (and (= (var-sets v) 0) (pair? s) (memq (car s) '(+ - * /))) (set-var-info! v #t))
                  (list 'let v (used s) rest))
                 ((droppable-op? s) rest)
                 (else (list 'let #f (used s) rest))))))
      ((do) (let ((rest (walk (caddr t))))
              (if (droppable-op? (cadr t)) rest (list 'do (used (cadr t)) rest))))
      ((call)
       (let ((v (cadr t)))
         (fresh! v)
         (let ((rest (walk (list-ref t 4))))
           (list 'call (and v (> (var-refs v) 0) v) (used (caddr t)) (map use! (cadddr t)) rest))))
      ((tail) (list 'tail (used (cadr t)) (map use! (caddr t))))
      ((return tail-apply return-to) (cons (car t) (map use! (cdr t))))
      ((goto) (cons 'goto (cons (cadr t) (map use! (cddr t)))))
      ((if) (let* ((a (walk (caddr t))) (b (walk (cadddr t)))) (list 'if (used (cadr t)) a b)))
      ((join) (match t ((_ j params after body)
                        (for-each fresh! params)
                        (let ((after (walk after))) (list 'join j params after (walk body))))))
      ((loop) (match t ((_ l params inits body)
                        (for-each fresh! params)
                        (let ((body (walk body))) (list 'loop l params (map use! inits) body))))))))

;; ---- All together --------------------------------------------------------------------------------

(define (improve proc)
  (match proc
    ((_ label params rest? nfree body info)
     (for-each forget! params)
     (let ((body (clean body)))
       (set! trail '())
       (for-each (lambda (p) (define-type! p 'any)) params)
       (let ((body (sweep (specialize body))))
         (list 'proc label params rest? nfree body
               (append (list-head info 4) (list (flonum-variables body)))))))))

(define (flonum-variables t)
  (let walk ((t t) (acc '()))
    (define (add v acc) (if (and v (var-info v)) (cons v acc) acc))
    (case (car t)
      ((let) (walk (cadddr t) (add (cadr t) acc)))
      ((do) (walk (caddr t) acc))
      ((call) (walk (list-ref t 4) acc))
      ((if) (walk (cadddr t) (walk (caddr t) acc)))
      ((join) (walk (list-ref t 4) (walk (cadddr t) (fold-left (lambda (acc v) (add v acc)) acc (caddr t)))))
      ((loop) (walk (list-ref t 4) (fold-left (lambda (acc v) (add v acc)) acc (caddr t))))
      (else acc))))

;; ---- Printing -------------------------------------------------------------------------------------

;; The IR as plain data: variables and labels become symbols like x.12.
(define (ir->datum x)
  (cond ((var? x) (symbol-append (var-name x) (string->symbol ".") (string->symbol (number->string (var-id x)))))
        ((label? x) (symbol-append (label-name x) (string->symbol ".") (string->symbol (number->string (label-id x)))))
        ((and (pair? x) (eq? (car x) 'quote)) x)
        ((pair? x) (cons (ir->datum (car x)) (ir->datum (cdr x))))
        (else x)))
