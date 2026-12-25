;; Improving the IR, one procedure at a time. Three passes:
;;
;;   clean       inline join points used once, unroll loops that never loop,
;;               do the first iteration of some loops separately
;;   specialize-types  infer types along every path, drop checks that cannot fail
;;   sweep       drop operations whose result is not used

;; ---- 1. Clean ----------------------------------------------------------------------------

;; (var-type v) is the atom replacing v, if any.
(define (resolve a) (if (record? a) (or (var-type a) a) a))
(define (forget! v) (set-var-type! v #f))

;; Clean can also make a copy, in which every variable and label is a new one.
(define copying? #f)
(define (binding v)                      ; the variable to bind in the output instead of v
  (cond ((not v) v)
        (copying? (set-var-type! v (copy-var v)) (var-type v))
        (else (forget! v) v)))

(define (map-atoms f s)
  (cond ((record? s) (f s))
        (else
         (case (car s)
           ((quote proc free self global %global) s)
           ((set-global! closure) (cons (car s) (cons (cadr s) (map f (cddr s)))))
           ((closure-set!) (list 'closure-set! (f (cadr s)) (caddr s) (f (cadddr s))))
           ((known) (cons 'known (cons (cadr s) (map f (cddr s)))))
           (else (cons (car s) (map f (cdr s))))))))

;; (label-info l) is #f, or the label replacing l, or (params after depth) if
;; gotos are to be replaced by the code they lead to. That is not done from
;; inside a loop: a loop should not contain what comes after it.
(define loop-depth 0)

(define (clean t)
  (case (car t)
    ((let) (let* ((s (map-atoms resolve (caddr t))) (v (binding (cadr t)))) (node4 'let v s (clean (cadddr t)) (cddddr t))))
    ((do) (node3 'do (map-atoms resolve (cadr t)) (clean (caddr t)) (cdddr t)))
    ((call)
     (let* ((f (map-atoms resolve (caddr t))) (args (map resolve (cadddr t))) (v (binding (cadr t))))
       (node5 'call v f args (clean (list-ref t 4)) (cdr (cddddr t)))))
    ((tail) (node3 'tail (map-atoms resolve (cadr t)) (map resolve (caddr t)) (cdddr t)))
    ((return tail-apply return-to) (cons (car t) (map resolve (cdr t))))
    ((if) (let* ((s (map-atoms resolve (cadr t))) (a (clean (caddr t)))) (node4 'if s a (clean (cadddr t)) (cddddr t))))
    ((join)
     (match t
       ((_ j params after body)
        (set-label-info! j (cond ((or (<= (label-uses j) 1) (trivial? after)) (list params after loop-depth))
                                 (copying? (copy-label j))
                                 (else #f)))
        (let ((body (clean body)) (info (label-info j)))
          (if (pair? info) body
              (let ((params (map binding params)))
                (list 'join (or info j) params (clean after) body)))))))
    ((loop)
     (match t
       ((_ l params inits body)
        (let ((inits (map resolve inits)))
          (cond ((= (label-uses l) 0) (for-each set-var-type! params inits) (clean body))
                ((and (not copying?) (worth-peeling? params body)) (peel l params inits body))
                (else (clean-loop l params inits body)))))))
    ((goto)
     (let ((info (label-info (cadr t))) (args (map resolve (cddr t))))
       (cond ((label? info) (cons 'goto (cons info args)))
             ((and info (or (= (caddr info) loop-depth) (trivial? (cadr info))))
              (for-each set-var-type! (car info) args)
              (clean (cadr info)))
             (else (set-label-info! (cadr t) #f)
                   (cons 'goto (cons (cadr t) args))))))))

(define (clean-loop l params inits body)
  (set-label-info! l (and copying? (copy-label l)))
  (set! loop-depth (+ loop-depth 1))
  (let* ((params (map binding params)) (body (clean body)))
    (set! loop-depth (- loop-depth 1))
    (list 'loop (or (label-info l) l) params inits body)))

;; Do the first iteration separately, then loop: what it learned about the
;; types of variables needs no checking in the others.
(define (peel l params inits body)
  (let ((again (copy-label l)) (next (map copy-var params)))
    (for-each set-var-type! params inits)
    (set-label-info! l again)
    (set! copying? #t)
    (set! loop-depth (+ loop-depth 1))
    (let ((first (clean body)))
      (set! copying? #f)
      (set! loop-depth (- loop-depth 1))
      (list 'join again next (clean-loop l params next body) first))))

;; Is this a small innermost loop, without calls, that indexes a vector or
;; string which is always the same?
(define peel-limit 150)
(define (worth-peeling? params body)
  (let ((size 0) (bound params) (found #f))
    (define (see! s)
      (set! size (+ size 1))
      (if (and (pair? s) (memq (car s) '(vector-ref vector-set! byte-ref byte-set!)) (not (memq (cadr s) bound)))
          (set! found #t)))
    (and (let walk ((t body))
           (case (car t)
             ((let) (see! (caddr t)) (set! bound (cons (cadr t) bound)) (walk (cadddr t)))
             ((do) (see! (cadr t)) (walk (caddr t)))
             ((if) (and (walk (caddr t)) (walk (cadddr t))))
             ((join) (set! bound (append (caddr t) bound)) (and (walk (cadddr t)) (walk (list-ref t 4))))
             ((loop call) #f)
             (else #t)))
         found (<= size peel-limit))))

;; Cheaper to repeat than to jump to.
(define (trivial? t)
  (case (car t)
    ((return) #t)
    ((goto) (let ((info (label-info (cadr t)))) (or (not (pair? info)) (trivial? (cadr info)))))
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
                   (set-var-type! a type)
                   ;; A fixnum can only be computed from fixnums.
                   (if (and (eq? type 'fix) (pair? (var-value a)) (arithmetic? (car (var-value a))))
                       (for-each (lambda (x) (learn! x 'fix)) (cdr (var-value a)))))))))
(define (undo-to! mark)
  (if (not (eq? trail mark))
      (begin (set-var-type! (caar trail) (cdar trail))
             (set! trail (cdr trail))
             (undo-to! mark))))

;; What has been learned since the trail was `mark`: ((variable . type) ...)
(define (facts-since mark)
  (let loop ((l trail) (facts '()))
    (cond ((eq? l mark) facts)
          ((assq (caar l) facts) (loop (cdr l) facts))
          (else (loop (cdr l) (cons (cons (caar l) (var-type (caar l))) facts))))))
(define (common-facts a b)
  (filter (lambda (f) (not (eq? (cdr f) 'any)))
          (map (lambda (f) (let ((g (assq (car f) b))) (cons (car f) (if g (type-join (cdr f) (cdr g)) 'any)))) a)))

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
        (shift-left (fix count) %shift-left) (shift-right (fix count) %shift-right)
        (wrap+ (fix fix) %wrap+) (wrap- (fix fix) %wrap-) (wrap* (fix fix) %wrap*)
        (fixnum->flonum (fix) %fixnum->flonum) (flonum->fixnum (flo) #f)
        (flsqrt (flo) %flsqrt) (flfloor (flo) %flfloor) (%need-flonum (flo any) #f)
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
  '((+ %fx+ %fl+) (- %fx- %fl-) (* %fx* %fl*) (%negate %fxnegate %fl*) (/ #f %fl/)
    (= %fx= %fl=) (< %fx< %fl<) (> %fx> %fl>) (<= %fx<= %fl<=) (>= %fx>= %fl>=)))

(define type-tests
  '((pair? . pair) (null? . null) (fixnum? . fix) (flonum? . flo) (char? . char) (symbol? . symbol)
    (string? . string) (vector? . vector) (procedure? . closure) (record? . record)
    (bignum? . bignum) (ratio? . ratio)))

;; These tell that both operands are fixnums.
(define (fixnum-test? op) (memq op '(%sum-fits? %difference-fits? %product-fits? %index?)))

;; Is atom a known to be what is wanted? A `count` is a number of bits to shift by.
(define (proves? a wanted)
  (if (eq? wanted 'count)
      (and (pair? a) (eq? (car a) 'quote) (fixnum? (cadr a)) (<= 0 (cadr a) 60))
      (type-fits? (type-of a) wanted)))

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
                        (proven? (every-pair? proves? args wanted)))
                   (for-each (lambda (a w) (learn! a (if (eq? w 'count) 'fix w))) args wanted)
                   (result! (primitive-result (primitive op))
                            (if (and proven? (cadr e)) (cons (cadr e) args) s)))))
              ((and (fixnum-test? op)
                    (any (lambda (a) (eq? (decided? (type-of a) 'fix) 'no)) (cdr s)))
               (result! 'bool ''#f))
              ((eq? op '%record?)
               (let ((wanted (descriptor (caddr s))) (type (type-of (cadr s))))
                 (result! 'bool (if (and wanted (eq? type wanted)) ''#t s))))
              ((and (eq? op '%root?) (not-negative? (caddr s) 8)) (result! 'bool ''#t))
              ((eq? op '%record) (result! (or (descriptor (cadr s)) 'record) s))
              ((and (eq? op 'global) (global-fixed? (global-info (cadr s))))
               (let ((known? (eq? (type-of (global-variable (cadr s))) 'bound)))
                 (learn! (global-variable (cadr s)) 'bound)
                 (result! 'any (if known? (list '%global (cadr s)) s))))
              ((memq op '(closure self)) (result! 'closure s))
              ((primitive op) => (lambda (p) (result! (primitive-result p) s)))
              (else (result! 'any s))))))

;; If atom a is the value of a global that never changes, the variable standing for that global.
(define (descriptor a)
  (let ((s (and (record? a) (var-value a))))
    (and (pair? s) (memq (car s) '(global %global)) (global-fixed? (global-info (cadr s)))
         (global-variable (cadr s)))))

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
          ((and (eq? ta 'flo) (eq? tb 'flo))
           (done 'flo (list flo-op a b)))
          ((and (eq? ta 'flo) (pair? b) (eq? tb 'fix)) (done 'flo (list flo-op a (flonum-constant b))))
          ((and (eq? tb 'flo) (pair? a) (eq? ta 'fix)) (done 'flo (list flo-op (flonum-constant a) b)))
          (else
           (learn! a 'num) (learn! b 'num)
           (done (if (or (eq? ta 'flo) (eq? tb 'flo)) 'flo 'num) s)))))

;; Is this flonum a sum of squares, or a root? It may be nan or -0.0. For (%root? root a), see src/r7rs.scm.
(define (not-negative? a depth)
  (let ((s (if (record? a) (var-value a) a)))
    (and (pair? s) (> depth 0)
         (case (car s)
           ((quote) (and (flonum? (cadr s)) (>= (cadr s) 0.)))
           ((%flsqrt) #t)
           ((%fl*) (or (and (record? (cadr s)) (eq? (cadr s) (caddr s)))
                       (and (not-negative? (cadr s) (- depth 1)) (not-negative? (caddr s) (- depth 1)))))
           ((%fl+) (and (not-negative? (cadr s) (- depth 1)) (not-negative? (caddr s) (- depth 1))))
           (else #f)))))

(define (flonum-constant a) (list 'quote (+ 0.0 (cadr a))))

;; Variables defined with type flo are marked in var-info for the back ends.
;; (var-value v) is the operation that computed v, or #f if not known.
(define (define-type! v type)
  (if v (begin (set-var-type! v type) (set-var-info! v (eq? type 'flo)) (set-var-value! v #f))))

;; What `if` tests: for a variable whose value is a test, that test. Then the
;; branches know what it tells, and most often the variable is not needed.
(define (tested s)
  (let ((value (and (record? s) (var-value s))))
    (if (and (pair? value) (or (eq? (car value) 'quote) (and (op-flag? (car value) 'test) (op-flag? (car value) 'pure))))
        value
        s)))

;; Arithmetic on numbers of any kind (src/arithmetic.scm), that is, a call: if one operand is a flonum, so is the
;; result. (Without this, one such call in a loop would spoil all its types.) If both are known to be
;; flonums, or one is a small constant, there is no need for the call.
;;
;; In R7RS programs, the other operand may be a complex number. In one that asks for these (src/r7rs-compile.scm), such a
;; result can be anything. In others it is tested after the call, which is rare: an error, but never a wrong number.
(define complex-numbers 'none)           ; or possible, or wanted
(define (arithmetic-call f)              ; the operation, or #f
  (let* ((name (called-name f)) (entry (any (lambda (e) (and (eq? (cadr e) name) e)) exact-operations)))
    (and entry (list-ref entry 4))))
(define (called-name f)                  ; with tower -s, the library's procedures are not known, but globals
  (cond ((and (pair? f) (eq? (car f) 'known)) (cadr f))
        ((and (record? f) (pair? (var-value f)) (memq (car (var-value f)) '(global %global))) (cadr (var-value f)))
        (else #f)))
(define (flonum-call? f args)
  (and (not (eq? complex-numbers 'wanted)) (memq (arithmetic-call f) '(+ - * /)) (any (lambda (a) (eq? (type-of a) 'flo)) args)))
(define (on-flonums-only? args)
  (and (any (lambda (a) (eq? (type-of a) 'flo)) args)
       (every (lambda (a) (or (eq? (type-of a) 'flo) (and (pair? a) (eq? (type-of a) 'fix) (<= -9007199254740992 (cadr a) 9007199254740992)))) args)))

;; Exact arithmetic gives a flonum on one path and another number on the others, where they join. Then what
;; follows gets a version of its own for flonums: there, all that is computed from this one is a flonum, too, and
;; stays in a register. In each procedure, not more than so many operations are copied.
(define split-limit 400)
(define split-budget 0)
(define (worth-splitting? params after body)
  (define (index? t)                     ; is a parameter used as one? Then it is no flonum.
    (let* ((s (case (car t) ((let) (caddr t)) ((do if) (cadr t)) (else #f))) (e (and (pair? s) (table-ref checked-operations (car s) #f))))
      (and e (not (every-pair? (lambda (a wanted) (not (and (eq? wanted 'fix) (memq a params)))) (cdr s) (car e))))))
  (and (> split-budget 0) (pair? params) (<= (tail-size after) split-budget)
       (unusual-path? body)
       (not (some-part? index? after))))
(define (unusual-path? body)
  (some-part? (lambda (t) (and (eq? (car t) 'call) (or (arithmetic-call (caddr t)) (eq? (called-name (caddr t)) 'r7:sqrt)))) body))

;; If that is too much to copy: most often only the next operation uses the parameters, as in (* x (sqrt y)), and then all
;; paths join again. So (join j params (join k more rest next) body) is (join k more rest (join j params next body)) if
;; `rest' does not mention the parameters, and there is only `next' to copy.
(define next-limit 20)
(define mentions #f)                     ; how often is each variable mentioned? A table, or #f where nothing is split
(define (count-mentions! t)
  (cond ((pair? t) (if (not (eq? (car t) 'quote)) (begin (count-mentions! (car t)) (count-mentions! (cdr t)))))
        ((var? t) (table-set! mentions (var-id t) (+ 1 (table-ref mentions (var-id t) 0))))))
(define (narrower-join t)                ; or #f
  (match t
    ((_ j params ('join k more rest next) body)
     (define (count v t) (cond ((pair? t) (if (eq? (car t) 'quote) 0 (+ (count v (car t)) (count v (cdr t))))) ((eq? t v) 1) (else 0)))
     (and mentions (pair? params) (unusual-path? body)
          (<= (tail-size next) next-limit)
          (every (lambda (p) (= (+ 1 (count p next)) (table-ref mentions (var-id p) 0))) params) ; and once in params
          (begin (set! split-budget (max split-budget (tail-size next)))
                 (list 'join k more rest (list 'join j params next body)))))
    (_ #f)))

;; Programs with integers only should not pay for this, and those without exact numbers not even for finding out. (That arithmetic tests for flonums tells nothing: it always does.)
(define (mentions-flonums? t)
  (cond ((not (pair? t)) #f)
        ((eq? (car t) 'quote) (flonum? (cadr t)))
        ((memq (car t) '(flsqrt flfloor fixnum->flonum flonum->fixnum)) #t)
        (else (or (mentions-flonums? (car t)) (mentions-flonums? (cdr t))))))
;; How many operations? Too many if there is a loop: it finds out its types itself.
(define (tail-size t)
  (case (car t)
    ((let) (+ 1 (tail-size (cadddr t))))
    ((do) (+ 1 (tail-size (caddr t))))
    ((call) (+ 1 (tail-size (list-ref t 4))))
    ((loop) (+ split-limit 1))
    ((if) (+ 1 (tail-size (caddr t)) (tail-size (cadddr t))))
    ((join) (+ (tail-size (cadddr t)) (tail-size (list-ref t 4))))
    (else 1)))

;; With new variables and labels for those bound in t.
(define (copy-tail t)
  (define new (make-table))
  (define (v x)
    (if x
        (let ((n (copy-var x)))
          (if mentions (table-set! mentions (var-id n) (table-ref mentions (var-id x) 0)))
          (table-set! new (var-id x) n)
          n)
        x))
  (define (l x) (let ((n (copy-label x))) (table-set! new (label-id x) n) n))
  (define (a x) (if (record? x) (table-ref new (if (label? x) (label-id x) (var-id x)) x) x))
  (define (s x) (map-atoms a x))
  (let copy ((t t))
    (case (car t)
      ((let) (let* ((e (s (caddr t))) (x (v (cadr t)))) (node4 'let x e (copy (cadddr t)) (cddddr t))))
      ((do) (node3 'do (s (cadr t)) (copy (caddr t)) (cdddr t)))
      ((call) (let* ((f (s (caddr t))) (args (map a (cadddr t))) (x (v (cadr t)))) (node5 'call x f args (copy (list-ref t 4)) (cdr (cddddr t)))))
      ((if) (let* ((c (s (cadr t))) (x (copy (caddr t)))) (node4 'if c x (copy (cadddr t)) (cddddr t))))
      ((join) (let* ((body (begin (l (cadr t)) (copy (list-ref t 4)))) (params (map v (caddr t))))
                (list 'join (a (cadr t)) params (copy (cadddr t)) body)))
      ((loop) (let* ((inits (map a (cadddr t))) (j (l (cadr t))) (params (map v (caddr t)))) (list 'loop j params inits (copy (list-ref t 4)))))
      ((tail) (node3 'tail (s (cadr t)) (map a (caddr t)) (cdddr t)))
      (else (cons (car t) (map a (cdr t)))))))

(define (specialize-types t)
  (case (car t)
    ((let) (let ((s (specialize-op (caddr t))))
             (define-type! (cadr t) result-type)
             (if (cadr t) (set-var-value! (cadr t) s))
             (node4 'let (cadr t) s (specialize-types (cadddr t)) (cddddr t))))
    ((do) (let ((s (specialize-op (cadr t)))) (node3 'do s (specialize-types (caddr t)) (cdddr t))))
    ((call)
     (match t
       ((_ v f args rest . at)
        (let ((op (arithmetic-call f)))
          (cond ((and op (on-flonums-only? args)) (specialize-types (node4 'let v (cons op args) rest at)))
                ((and (flonum-call? f args) (not (eq? complex-numbers 'none)))
                 (let ((result (new-var 'result)))
                   (define-type! result 'any)
                   (node5 'call result f args
                          (specialize-types (node4 'let v (list '%need-flonum result (list 'quote op)) rest at)) at)))
                (else (define-type! v (if (flonum-call? f args) 'flo 'any))
                      (node5 'call v f args (specialize-types rest) at)))))))
    ;; Never a tail call: if it is an error, the backtrace tells where, and the operands (see also live.scm).
    ((tail)
     (if (arithmetic-call (cadr t))
         (let ((v (new-var 'result))) (specialize-types (node5 'call v (cadr t) (caddr t) (list 'return v) (cdddr t))))
         t))
    ((if)
     (let ((s (specialize-op (tested (cadr t)))))
       (cond ((and (pair? s) (eq? (car s) 'quote)) (specialize-types (if (cadr s) (caddr t) (cadddr t))))
             (else
              (let ((mark trail))
                (if (pair? s)
                    (let ((test (assq (car s) type-tests)))
                      (cond (test (learn! (cadr s) (cdr test)))
                            ((fixnum-test? (car s)) (learn! (cadr s) 'fix) (learn! (caddr s) 'fix))
                            ((eq? (car s) '%record?) (learn! (cadr s) (or (descriptor (caddr s)) 'record))))))
                (let ((a (specialize-types (caddr t))))
                  (undo-to! mark)
                  (let ((b (specialize-types (cadddr t))))
                    (undo-to! mark)
                    (node4 'if s a b (cddddr t)))))))))
    ((goto)                              ; (label-info l) is (types), or (types facts mark flonums signs) for a join
     (let* ((info (label-info (cadr t))) (types (map type-join (car info) (map type-of (cddr t)))))
       (cond ((and (pair? (cdr info)) (cadddr info) (any (lambda (a) (eq? (type-of a) 'flo)) (cddr t)))
              (specialize-types (cons 'goto (cons (cadddr info) (cddr t)))))       ; to the version for flonums
             (else
              (set-label-info! (cadr t)
                (if (null? (cdr info)) (list types)
                    (let ((facts (facts-since (caddr info))))
                      (list types (if (cadr info) (common-facts (cadr info) facts) facts) (caddr info) (cadddr info)
                            (map (lambda (sign a) (and sign (eq? (type-of a) 'flo) (not-negative? a 8))) (list-ref info 4) (cddr t))))))
              t))))
    ((join)
     (match t
       ((_ j params after body)
        (let* ((split? (worth-splitting? params after body)) (narrower (and (not split?) (narrower-join t))))
          (if narrower (specialize-types narrower) (specialize-join t split?))))))
    ((loop)
     (match t
       ((_ l params inits body)
        ;; Assume the types of the initial values; widen until the jumps back agree. An inner
        ;; loop starts with what it found the last time: else n nested loops take 2^n attempts.
        (let try ((types (if (label-info l) (map type-join (car (label-info l)) (map type-of inits)) (map type-of inits)))
                  (budget split-budget))
          (set! split-budget budget)
          (for-each define-type! params types)
          (set-label-info! l (list types))
          (let* ((mark trail) (new (specialize-types body)))
            (undo-to! mark)
            (let ((found (car (label-info l))))
              (if (every-pair? eq? found types)
                  (list 'loop l params inits new)
                  (try found budget))))))))
    (else t)))

(define (specialize-join t split?)       ; split?: with a version of its own for flonums
  (match t
    ((_ j params after body)
     (let ((f (and split? (copy-label j))) (mark trail))
       (define (reached? j) (cadr (label-info j)))
       (define (after-join j params after)
         (undo-to! mark)
         (for-each (lambda (p type sign)
                     (define-type! p (or type 'any))
                     (if (and p sign) (set-var-value! p (list '%flsqrt p)))) ; that is, not-negative?
                   params (car (label-info j)) (list-ref (label-info j) 4))
         (for-each (lambda (f) (learn! (car f) (cdr f))) (or (cadr (label-info j)) '()))
         (specialize-types after))
       (define (nothing-known f) (list (map (lambda (p) #f) params) #f trail f (map (lambda (p) #t) params)))
       (if f (set-label-info! f (nothing-known #f)))
       (set-label-info! j (nothing-known f))
       (let ((body (specialize-types body)))
         (cond ((not (or (reached? j) (and f (reached? f)))) body)   ; what would follow must not spoil types
               ((not (and f (reached? f))) (list 'join j params (after-join j params after) body))
               ((not (reached? j)) (list 'join f params (after-join f params after) body))
               (else
                (set! split-budget (- split-budget (tail-size after)))
                (let* ((copy (copy-tail (list 'loop f params '() after)))
                       (on-flonums (after-join f (caddr copy) (list-ref copy 4))))
                  (list 'join f (caddr copy) on-flonums
                        (list 'join j params (after-join j params after) body))))))))))

;; Is this atom held as a double? Arithmetic with one of them is done on doubles.
(define (double-atom? a)
  (if (record? a) (var-info a) (flonum? (cadr a))))
(define (arithmetic? op) (and (assq op arithmetic-variants) #t))
(define flonum-ops (append '(%flsqrt %flfloor %root?) (map caddr arithmetic-variants)))   ; they take doubles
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
    (let ((params (and (pair? s) (typed-parameters (car s)))))
      (if params
          (cons (car s) (map (lambda (p a) (if (double-parameter? p) (use-double! a) (use! a))) params (cdr s)))
          (used-by-operation s))))
  (define (used-by-operation s)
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
                  (if (and (= (var-sets v) 0) (pair? s) (memq (car s) '(+ - * %negate /))) (set-var-info! v #t))
                  (node4 'let v (used s) rest (cddddr t)))
                 ((droppable-op? s) rest)
                 (else (node4 'let #f (used s) rest (cddddr t)))))))
      ((do) (let ((rest (walk (caddr t))))
              (if (droppable-op? (cadr t)) rest (node3 'do (used (cadr t)) rest (cdddr t)))))
      ((call)
       (let ((v (cadr t)))
         (fresh! v)
         (let ((rest (walk (list-ref t 4))))
           (node5 'call (and v (> (var-refs v) 0) v) (used (caddr t)) (map use! (cadddr t)) rest (cdr (cddddr t))))))
      ((tail) (node3 'tail (used (cadr t)) (map use! (caddr t)) (cdddr t)))
      ((return tail-apply return-to) (cons (car t) (map use! (cdr t))))
      ((goto) (cons 'goto (cons (cadr t) (map use! (cddr t)))))
      ((if) (let* ((a (walk (caddr t))) (b (walk (cadddr t)))) (node4 'if (used (cadr t)) a b (cddddr t))))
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
       (set! split-budget (if (and exact-names (mentions-flonums? body)) split-limit 0))
       (set! mentions (and (> split-budget 0) (make-table)))
       (if mentions (count-mentions! body))
       (for-each (lambda (p) (define-type! p 'any)) params)
       (let ((body (specialize-types body)))
         (undo-to! '())                   ; that a global is bound holds on these paths only
         (let ((body (sweep body)))
           (list 'proc label params rest? nfree body
                 (append (list-head info 4) (list (flonum-variables body))))))))))

(define (flonum-variables t)
  (let walk ((t t) (acc '()))
    (define (add v acc) (if (and v (var-info v)) (cons v acc) acc))
    (case (car t)
      ((let) (walk (cadddr t) (add (cadr t) acc)))
      ((do) (walk (caddr t) acc))
      ((call) (walk (list-ref t 4) (add (cadr t) acc)))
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
