;; The front end for R7RS programs: libraries, hygienic macros, and the forms of
;; the report -> the core language, as produced by src/expand.scm.
;;
;; It takes the place of the core's expander, and shares the rest of the
;; compiler. Compiled into programs that use `eval`, it serves there too.
;;
;; Hygiene is by renaming ("Macros That Work", Clinger and Rees, 1991). A name
;; that a macro inserts becomes an alias: a new identifier, which remembers the
;; name and the environment of the macro definition. Binding forms bind aliases
;; like any identifier, so they capture nothing. An alias that is not bound
;; where it is used means what its name means where the macro was defined.

;; ---- Identifiers and environments ----------------------------------------------------

(define-record alias
  name                                   ; a symbol, or another alias
  environment                            ; in which to look it up, if it is not bound itself
  number)

(define alias-count 0)
(define (new-alias name environment)
  (set! alias-count (+ alias-count 1))
  (make-alias name environment alias-count))

(define (identifier? x) (or (symbol? x) (alias? x)))
(define (identifier-symbol x) (if (alias? x) (identifier-symbol (alias-name x)) x))

;; An environment is a chain of scopes ending with a module.
(define-record scope
  bindings                               ; ((identifier . meaning) ...); grows as definitions are found
  parent)

;; The top level of a library, of the program, or of `eval`.
(define-record module
  name                                   ; prefix of its global variables, a string
  table                                  ; symbol -> meaning
  aliases                                ; ((alias . meaning) ...): defined by a macro expansion
  default)                               ; symbol -> meaning if it is not in the table, or #f

(define (new-module name default) (make-module name (make-table) '() default))

;; What an identifier can mean:
;;   a `var` record      a local variable
;;   (global . g)        the global variable g of the core
;;   a `special` record  a form that this file expands
;;   a `macro` record    a macro
;;   #f                  nothing
;; Two identifiers are the same (for literals of macros, `else`...) if their
;; meanings are the same object: imports share it.
(define-record special name expander)    ; expander: form, environment -> core expression
(define-record macro transformer)        ; transformer: form, environment -> form

(define (lookup id env)
  (cond ((scope? env)
         (let ((binding (assq id (scope-bindings env))))
           (if binding (cdr binding) (lookup id (scope-parent env)))))
        ((symbol? id)
         (let ((meaning (table-ref (module-table env) id #f)))
           (if (or meaning (not (module-default env))) meaning
               (let ((meaning ((module-default env) id)))
                 (if meaning (table-set! (module-table env) id meaning))
                 meaning))))
        ((assq id (module-aliases env)) => cdr)
        (else (lookup (alias-name id) (alias-environment id)))))

(define (bind! id meaning env)
  (cond ((scope? env) (set-scope-bindings! env (cons (cons id meaning) (scope-bindings env))))
        ((symbol? id) (table-set! (module-table env) id meaning))
        (else (set-module-aliases! env (cons (cons id meaning) (module-aliases env))))))

(define (same-identifier? a env-a b env-b)
  (let ((meaning-a (lookup a env-a)) (meaning-b (lookup b env-b)))
    (if (or meaning-a meaning-b)
        (eq? meaning-a meaning-b)
        (eq? (identifier-symbol a) (identifier-symbol b)))))

;; Does x, in env, mean what `name` means in the report? If it means nothing,
;; for lack of an import, its name decides.
(define (standard? x name env)
  (and (identifier? x)
       (let ((meaning (lookup x env)))
         (if meaning (eq? meaning (lookup name base-module)) (eq? (identifier-symbol x) name)))))

;; ---- Errors ----------------------------------------------------------------------------

;; The forms we are in, innermost first: macro uses, definitions, elements of
;; bodies. What a macro makes has no position in the source, so errors refer to
;; the first of these forms that has one.
(define enclosing-forms '())
(define (within form thunk)
  (let ((saved enclosing-forms))
    (set! enclosing-forms (cons form saved))
    (let ((result (thunk)))
      (set! enclosing-forms saved)
      result)))

;; Where the pairs read come from: pair -> (path . line)
(define source-places (make-identities))

;; Of the first of the forms that has a position: (path . line) or #f; "path:line"
(define (place-of forms)
  (any (lambda (x) (and (pair? x) (identity-ref source-places x #f))) (append forms enclosing-forms)))
;; `new` replaces the form x: if it has no position, let it have that of x.
(define (at-place-of x new)
  (let ((place (place-of (list x))))
    (if (and place (pair? new) (not (identity-ref source-places new #f)))
        (identity-set! source-places new place))
    new))

(define (position-of forms)
  (let ((place (place-of forms)))
    (and place (string-append (car place) ":" (number->string (cdr place))))))

(define (r7rs-error message form)
  (r7:raise (make-condition 'syntax
                            (string-append (or (position-of (list form)) source-file) ": " message)
                            (list (strip form)))))

(define (check-form ok? form) (if (not ok?) (r7rs-error "bad syntax:" form)))
(define (check-length form least)        ; a list of at least that many elements
  (check-form (and (list? form) (>= (length form) least)) form))

;; ---- Expressions -------------------------------------------------------------------------

(define (expand-r7rs x env)
  (cond ((identifier? x) (expand-identifier x env))
        ((pair? x)
         (let ((meaning (if (identifier? (car x)) (lookup (car x) env) #f)))
           (cond ((special? meaning) ((special-expander meaning) x env))
                 ((macro? meaning)
                  (within x (lambda () (expand-r7rs ((macro-transformer meaning) x env) env))))
                 (else (expand-application x env)))))
        ((null? x) (r7rs-error "() is not an expression, quote it" x))
        (else (literal (strip x)))))

(define (expand-each l env) (map (lambda (x) (expand-r7rs x env)) l))

(define (expand-identifier x env)
  (let ((meaning (lookup x env)))
    (cond ((var? meaning) meaning)
          ((pair? meaning) (list 'global (cdr meaning)))
          ((not meaning) (list 'global (unbound-global x env)))
          (else (r7rs-error "this is syntax, not a variable:" x)))))

;; The global for an identifier that means nothing. Using it will be an error at
;; run time, unless it is defined in the meantime (by a later `eval`).
(define (unbound-global x env)
  (let ((module (let loop ((env env)) (if (scope? env) (loop (scope-parent env)) env))))
    (warn-unbound (identifier-symbol x) (position-of '()))
    (module-global (identifier-symbol x) module)))

(define (warn-unbound symbol where) (void))    ; the compiler says something (src/r7rs-compile.scm)

(define (module-global symbol module)
  (string->symbol (string-append (module-name module) (symbol-name symbol))))

;; Arithmetic may be nested, and the arguments of a call are expanded only once, so
;; first of all we see whether this is arithmetic.
(define (expand-application x env)
  (check-form (list? x) x)
  (if (operation-of x env)
      (expand-arithmetic x env)
      (let* ((f (expand-r7rs (car x) env)) (args (expand-each (cdr x) env)) (n (length args)))
        (if (not (and (pair? f) (eq? (car f) 'global)))
            (cons 'call (cons f args))
            (let* ((g (cadr f)) (binary (if (= n 2) (assq g r7rs-binary-versions) #f)))
              (cond (binary (list 'call (list 'global (cdr binary)) (car args) (cadr args)))
                    ((and (primitive g) (or (not (primitive-args (primitive g))) (= n (primitive-args (primitive g)))))
                     (cons 'prim (cons g args)))
                    (else (cons 'call (cons f args)))))))))

;; ---- Arithmetic ----------------------------------------------------------------------------

;; Arithmetic on fixnums and on flonums is done in line; the rest, and overflow, is a
;; call to a procedure of lib/r7rs/numbers.scm. For a single operation:
;;
;;   (if (and (fixnum? a) (fixnum? b) no-overflow) (wrap+ a b)
;;       (if (and (flonum? a) (flonum? b)) (+ a b) (%r7+ a b)))
;;
;; Nested operations, such as (+ (* a b) c), first test if a, b and c are all flonums,
;; to do everything with doubles in registers; otherwise it is one operation after
;; the other.
;;
;; If one argument is a flonum, so is the result, also that of %r7+. We tell the
;; optimizer by multiplying it by 1., which changes nothing: then in a loop with
;; (+ sum x), where sum starts as 0., it can keep sum in a register, whatever x is.

(define-record operation
  global                                 ; the procedure for all other cases
  flonum                                 ; primitive -> expression, for flonums
  fixnum                                 ; the same for fixnums, or #f
  no-overflow)                           ; and arguments, result -> is that correct?

(define arithmetic-operations            ; ((procedure operation [unary operation]) ...)
  (let ()
    (define (prim . l) (cons 'prim l))
    (define (binary op) (lambda (a b) (prim op a b)))
    (define (always . l) ''#t)
    ;; Additions wrap. The result is wrong if it and `other' both differ in sign from a.
    (define (signs-agree result a other)
      (prim '>= (prim 'bitwise-and (prim 'bitwise-xor result a) other) ''0))
    ;; Are a and b in [-2^29, 2^29)? Then this is in [0, 2^30).
    (define (both-small a b result)
      (let ((x (new-var 'operand)) (middle ''536870912))
        (list 'let (list (list x (prim 'bitwise-or (prim 'wrap+ a middle) (prim 'wrap+ b middle))))
              (list 'if (prim '>= x ''0) (prim '< x ''1073741824) ''#f))))
    (define (comparison name op)
      (list name (make-operation (cdr (assq name r7rs-binary-versions)) (binary op) (binary op) always)))
    (list
     (list 'r7:+ (make-operation '%r7+ (binary '+) (binary 'wrap+)
                               (lambda (a b result) (signs-agree result a (prim 'bitwise-xor result b)))))
     (list 'r7:- (make-operation '%r7- (binary '-) (binary 'wrap-)
                               (lambda (a b result) (signs-agree result a (prim 'bitwise-xor a b))))
           (make-operation 'r7:- (lambda (a) (prim '* ''-1. a)) (lambda (a) (prim 'wrap- ''0 a)) ; (- 0.) is -0.
                           (lambda (a result) (list 'if (prim 'eq? a result) (prim 'eq? a ''0) ''#t))))
     (list 'r7:* (make-operation '%r7* (binary '*) (binary 'wrap*) both-small))
     (list 'r7:/ (make-operation '%r7/ (binary '/) #f #f))
     (list 'r7:sqrt #f (make-operation 'r7:sqrt (lambda (a) (prim 'flsqrt a)) #f #f))
     (list 'r7:inexact #f (make-operation 'r7:inexact (lambda (a) a) (lambda (a) (prim 'fixnum->flonum a)) always))
     (comparison 'r7:= '=) (comparison 'r7:< '<) (comparison 'r7:> '>)
     (comparison 'r7:<= '<=) (comparison 'r7:>= '>=))))
(define (comparison? name) (memq name '(r7:= r7:< r7:> r7:<= r7:>=)))
;; Can it be part of a tree? A comparison is no number, and `inexact' is there for what is no flonum.
(define (nests? name) (not (or (comparison? name) (eq? name 'r7:inexact))))

;; If x is arithmetic: (procedure operation [unary operation]).
(define (operation-of x env)
  (let ((meaning (if (and (list? x) (pair? x) (identifier? (car x))) (lookup (car x) env) #f))
        (n (length (if (list? x) x '()))))
    (define entry (if (pair? meaning) (assq (cdr meaning) arithmetic-operations) #f))
    (if (and entry
             (case n
               ((0 1) #f)
               ((2) (pair? (cddr entry)))
               ((3) (cadr entry))
               (else (and (cadr entry) (not (comparison? (car entry)))))))
        entry
        #f)))

;; A tree is (operation tree ...), a variable, or a constant (quote number). Other
;; operands are bound to variables, in order, before anything is computed.
(define (expand-arithmetic x env)
  (define bindings '())                  ; ((variable expression) ...), latest first
  (define (bind e)
    (let ((v (new-var 'operand))) (set! bindings (cons (list v e) bindings)) v))
  (define (constant? t) (and (pair? t) (eq? (car t) 'quote)))
  (define (operand x)
    (let ((entry (operation-of x env)))
      (if (and entry (nests? (car entry)))
          (within x (lambda () (tree x entry)))
          (let ((e (expand-r7rs x env)))
            (if (and (constant? e) (exact-as-flonum? (cadr e))) e (bind e))))))
  (define (tree x entry)
    (let ((l (map operand (cdr x))))
      (if (null? (cdr l))
          (node (caddr entry) l)
          (fold-left (lambda (a b) (node (cadr entry) (list a b))) (car l) (cdr l)))))
  ;; On constants only, flonums could give another result: (* x (/ 1 3)).
  (define (node operation l)
    (if (every constant? l) (bind (one-by-one (cons operation (map bind l)) #t)) (cons operation l)))
  (let* ((t (tree x (operation-of x env))) (variables (if (pair? t) (delete-duplicates (tree-variables t)) '())))
    (fold-left (lambda (body binding) (list 'let (list binding) body))
               (cond ((not (pair? t)) t)
                     ((not (any nested? (cdr t))) (one-by-one t #t))
                     (else (list 'if (all-true (map (lambda (v) (list 'prim 'flonum? v)) variables))
                                 (on-flonums t)
                                 (one-by-one t #f))))
               bindings)))

;; Numbers that can take part in arithmetic on flonums, also in comparisons.
(define (exact-as-flonum? x) (or (flonum? x) (and (fixnum? x) (<= -9007199254740992 x 9007199254740992))))

(define (flonum-constant? a) (and (pair? a) (eq? (car a) 'quote) (flonum? (cadr a))))

(define (nested? t) (and (pair? t) (operation? (car t))))

(define (tree-variables t)
  (cond ((var? t) (list t)) ((eq? (car t) 'quote) '()) (else (append-map tree-variables (cdr t)))))

(define (all-true l) (if (null? (cdr l)) (car l) (list 'if (car l) (all-true (cdr l)) ''#f)))

;; The value of a tree whose variables are all flonums
(define (on-flonums t)
  (cond ((var? t) t)
        ((eq? (car t) 'quote) (if (fixnum? (cadr t)) (list 'quote (fixnum->flonum (cadr t))) t))
        (else (apply (operation-flonum (car t)) (map on-flonums (cdr t))))))

;; For what is neither two fixnums nor two flonums
(define (slow-call operation atoms)
  (let ((call (cons 'call (cons (list 'global (operation-global operation)) atoms)))
        (tests (map (lambda (v) (list 'prim 'flonum? v)) (filter var? atoms))))
    (define (as-flonum e) (list 'prim '* e ''1.))
    (cond ((not (memq (operation-global operation) '(%r7+ %r7- %r7* %r7/))) call)
          ((any flonum-constant? atoms) (as-flonum call))
          ((null? (cdr tests)) call)
          (else (let ((result (new-var 'operand)))
                  (list 'let (list (list result call))
                        (list 'if (list 'if (car tests) ''#t (cadr tests)) (as-flonum result) result)))))))

;; ... or anything. flonums?: treat those in line, too.
(define (one-by-one t flonums?)
  (if (not (nested? t))
      t
      (let* ((operation (car t))
             (operands (map (lambda (t) (one-by-one t flonums?)) (cdr t)))
             (atoms (map (lambda (t e) (if (nested? t) (new-var 'operand) e)) (cdr t) operands))
             (variables (filter var? atoms))
             (general (slow-call operation atoms))
             (otherwise (if flonums?
                            (list 'if (all-true (map (lambda (v) (list 'prim 'flonum? v)) variables))
                                  (on-flonums (cons operation atoms)) general)
                            general)))
        (list 'let (filter (lambda (b) (not (eq? (car b) (cadr b)))) (map list atoms operands))
              (if (and (operation-fixnum operation) (not (any flonum-constant? atoms)))
                  (let ((result (apply (operation-fixnum operation) atoms)))
                    (list 'if
                          (all-true (append (map (lambda (v) (list 'prim 'fixnum? v)) variables)
                                            (list (apply (operation-no-overflow operation) (append atoms (list result))))))
                          result
                          otherwise))
                  otherwise)))))

;; ---- Constants -----------------------------------------------------------------------------

;; Turn the aliases in a datum back into symbols. What does not contain any is
;; not copied, so that constants keep their identity; and since macros do not
;; make circular data, there is nothing to look for in it.
(define (strip x)
  (define (walk x)
    (cond ((alias? x) (identifier-symbol x))
          ((pair? x)
           (let ((a (walk (car x))) (d (walk (cdr x))))
             (if (and (eq? a (car x)) (eq? d (cdr x))) x (cons a d))))
          ((vector? x)
           (let* ((old (vector->list x)) (new (walk old)))
             (if (eq? old new) x (list->vector new))))
          (else x)))
  (if (circular? x) x (walk x)))

(define (circular? x) (and (= (%steps-left x 10000) 0) (if (%find-labels x #f) #t #f)))

;; The core expression for a constant. With `eval`, it is the object itself. The
;; compiler replaces this procedure, as not all objects can be static data.
(define (literal x) (list 'quote x))

;; ---- Bodies ----------------------------------------------------------------------------------

;; Expand macros until the form is something else. That will be expanded later:
;; let it have the position of the macro use.
(define (expand-macros x env)
  (let ((meaning (if (and (pair? x) (identifier? (car x))) (lookup (car x) env) #f)))
    (if (macro? meaning)
        (within x
          (lambda ()
            (at-place-of x (expand-macros ((macro-transformer meaning) x env) env))))
        x)))

;; Which of the forms that a body or a top level treats specially is x? Its
;; name, or #f.
(define (definition-kind x env)
  (let ((meaning (if (and (pair? x) (identifier? (car x))) (lookup (car x) env) #f)))
    (if (and (special? meaning) (memq (special-name meaning) '(begin define define-syntax)))
        (special-name meaning)
        #f)))

;; Go through the forms of a body or top level, expanding macros and collecting
;; definitions in env. `define!` makes the variable for an identifier. Returns
;; ((variable . expression) or (#f . expression) ...), to be expanded when all
;; the definitions are known.
(define (scan-forms forms env define!)
  (let loop ((forms forms) (items '()))
    (if (null? forms)
        (reverse items)
        (let* ((x (expand-macros (car forms) env)) (kind (definition-kind x env)))
          (case kind
            ((begin) (check-length x 1) (loop (append (cdr x) (cdr forms)) items))
            ((define)
             (let* ((definition (definition-parts x)) (variable (define! (car definition))))
               (loop (cdr forms) (cons (cons variable (cdr definition)) items))))
            ((define-syntax)
             (check-form (and (list? x) (= (length x) 3) (identifier? (cadr x))) x)
             (bind! (cadr x) (syntax-meaning (caddr x) env) env)
             (loop (cdr forms) items))
            (else (loop (cdr forms) (cons (cons #f x) items))))))))

;; (define (f . formals) body ...) or (define x e)  ->  (name . expression)
(define (definition-parts x)
  (check-length x 3)
  (cond ((pair? (cadr x))
         (check-form (identifier? (caadr x)) x)
         (cons (caadr x) (at-place-of x (cons (base 'lambda) (cons (cdadr x) (cddr x))))))
        (else
         (check-form (and (identifier? (cadr x)) (null? (cdddr x))) x)
         (cons (cadr x) (caddr x)))))

(define (expand-r7rs-body forms env x)
  (check-form (and (list? forms) (pair? forms)) x)
  (let* ((scope (make-scope '() env))
         (items (scan-forms forms scope
                  (lambda (id)
                    (check-distinct-r7rs id (map car (scope-bindings scope)) x)
                    (let ((v (new-var (identifier-symbol id)))) (bind! id v scope) v)))))
    (define (value item) (expand-value (car item) (cdr item) scope))
    ;; What follows the last definition is the body proper.
    (let loop ((l (reverse items)) (body '()))
      (cond ((and (pair? l) (not (caar l))) (loop (cdr l) (cons (value (car l)) body)))
            ((null? body) (r7rs-error "a body must end with an expression:" x))
            ((null? l) (make-begin body))
            (else
             (list 'letrec
                   (map (lambda (item) (list (or (car item) (new-var 'ignored)) (value item))) (reverse l))
                   (make-begin body)))))))

;; Expand x, the value of variable v (a var record, symbol, or #f). A procedure
;; is given the name of the variable.
(define (expand-value v x env)
  (let ((e (within x (lambda () (expand-r7rs x env)))))
    (if (and v (pair? e) (eq? (car e) 'lambda) (not (cadr e)))
        (cons 'lambda (cons (if (var? v) (var-name v) (%without-prefix v)) (cddr e)))
        e)))

;; ---- The forms -------------------------------------------------------------------------------

;; Definitions of this module's forms, and of the procedures, are visible to all
;; macros of the report. A name it does not know is a global of the core.
(define base-module (new-module "" (lambda (symbol) (cons 'global symbol))))
(define (base name) (new-alias name base-module))

(define (define-special name expander) (bind! name (make-special name expander) base-module))
(define (define-r7rs-macro name transformer) (bind! name (make-macro transformer) base-module))

(for-each (lambda (l)
            (for-each (lambda (name)
                        (if (not (table-has? (module-table base-module) name))
                            (bind! name
                                   (cons 'global (if (memq name r7rs-core-names) name (symbol-append "r7:" name)))
                                   base-module)))
                      (cdr l)))
          (built-in-libraries))

(define-special 'quote
  (lambda (x env) (check-form (and (list? x) (= (length x) 2)) x) (literal (strip (cadr x)))))

(define-special 'if
  (lambda (x env)
    (check-form (and (list? x) (<= 3 (length x) 4)) x)
    (let ((parts (expand-each (cdr x) env)))
      (cons 'if (if (null? (cddr parts)) (append parts (list void-constant)) parts)))))

(define-special 'set!
  (lambda (x env)
    (check-form (and (list? x) (= (length x) 3) (identifier? (cadr x))) x)
    (let ((target (expand-identifier (cadr x) env)) (value (expand-r7rs (caddr x) env)))
      (cond ((var? target) (list 'set-local! target value))
            ((global-of-core? (cadr target)) (r7rs-error "cannot assign to a standard procedure:" x))
            (else (list 'set-global! (cadr target) value))))))

;; Those of modules have a prefix with a parenthesis or colon at the end (see
;; `library-prefix`).
(define (global-of-core? g)
  (or (string-prefix? "r7:" (symbol-name g)) (if (memq g r7rs-core-names) #t #f)))

(define-special 'begin
  (lambda (x env)
    (check-length x 1)
    (if (null? (cdr x)) void-constant (make-begin (expand-each (cdr x) env)))))

(define-special 'lambda
  (lambda (x env) (check-length x 3) (expand-procedure (cadr x) (cddr x) env x)))

(define (expand-procedure formals body env x)
  (let loop ((l formals) (ids '()))
    (cond ((pair? l)
           (check-form (identifier? (car l)) x)
           (check-distinct-r7rs (car l) ids x)
           (loop (cdr l) (cons (car l) ids)))
          (else
           (check-form (or (null? l) (identifier? l)) x)
           (check-distinct-r7rs l ids x)
           (let* ((ids (reverse (if (null? l) ids (cons l ids)))) (vars (variables-for ids)))
             (list 'lambda #f vars (not (null? l))
                   (expand-r7rs-body body (make-scope (map cons ids vars) env) x)
                   ;; What debuggers see: the position, and the source without the body.
                   (append (list (position-of (cons x body)) 'lambda (strip formals)) (if keep-source? (core-source (strip body)) '(...)))))))))
(define keep-source? #f)                 ; for the REPL and the debugger

;; x as the core can print it, and keep it as static data: it has other strings.
(define (core-source x)
  (define (walk x)
    (cond ((pair? x) (cons (walk (car x)) (walk (cdr x))))
          ((vector? x) (list->vector (map walk (vector->list x))))
          ((text? x) (text->utf8 x))
          ((record? x) '...)
          (else x)))
  (if (circular? x) '(...) (walk x)))

(define (variables-for ids) (map (lambda (id) (new-var (identifier-symbol id))) ids))

;; (let ((x e) ...) body ...) and (let name ((x e) ...) body ...)
(define-special 'let
  (lambda (x env)
    (check-length x 3)
    (if (identifier? (cadr x))
        (let* ((name (cadr x)) (bindings (check-bindings-r7rs (caddr x) x))
               (inits (expand-each (map cadr bindings) env))
               (loop (new-var (identifier-symbol name))))
          (check-length x 4)
          (list 'letrec
                (list (list loop
                            (expand-value loop
                                          (cons (base 'lambda) (cons (map car bindings) (cdddr x)))
                                          (make-scope (list (cons name loop)) env))))
                (cons 'call (cons loop inits))))
        (let* ((bindings (check-bindings-r7rs (cadr x) x)) (ids (map car bindings)) (vars (variables-for ids))
               (values (map (lambda (v b) (expand-value v (cadr b) env)) vars bindings))
               (body (expand-r7rs-body (cddr x) (make-scope (map cons ids vars) env) x)))
          (if (null? bindings) body (list 'let (map list vars values) body))))))

(define (check-bindings-r7rs l x)
  (check-form (and (list? l)
                   (every (lambda (b) (and (list? b) (= (length b) 2) (identifier? (car b)))) l))
              x)
  (let loop ((ids (map car l)))
    (when (pair? ids) (check-distinct-r7rs (car ids) (cdr ids) x) (loop (cdr ids))))
  l)
(define (check-distinct-r7rs id others x)
  (if (memq id others)
      (r7rs-error (string-append "two variables with the name `" (symbol->string (identifier-symbol id)) "' in") x)))

(define (expand-letrec-r7rs x env)
  (check-length x 3)
  (let* ((bindings (check-bindings-r7rs (cadr x) x)) (ids (map car bindings)) (vars (variables-for ids))
         (scope (make-scope (map cons ids vars) env))
         (values (map (lambda (v b) (expand-value v (cadr b) scope)) vars bindings))
         (body (expand-r7rs-body (cddr x) scope x)))
    (if (null? bindings) body (list 'letrec (map list vars values) body))))
(define-special 'letrec expand-letrec-r7rs)
(define-special 'letrec* expand-letrec-r7rs)

(define (expand-let-syntax recursive?)
  (lambda (x env)
    (check-length x 3)
    (let* ((bindings (check-bindings-r7rs (cadr x) x)) (scope (make-scope '() env)))
      (set-scope-bindings! scope
        (map (lambda (b) (cons (car b) (syntax-meaning (cadr b) (if recursive? scope env)))) bindings))
      (expand-r7rs-body (cddr x) scope x))))
(define-special 'let-syntax (expand-let-syntax #f))
(define-special 'letrec-syntax (expand-let-syntax #t))

(for-each (lambda (name)
            (define-special name (lambda (x env) (r7rs-error "a definition is not allowed here:" x))))
          '(define define-syntax))
(for-each (lambda (name)
            (define-special name (lambda (x env) (r7rs-error "bad use of auxiliary syntax:" x))))
          '(else => ... _ unquote unquote-splicing syntax-rules))

;; Included files are read as they are met, and take the place of the form.
;; Paths are relative to the file being compiled.
(define (include-forms fold?)
  (lambda (x env)
    (check-form (and (list? x) (pair? (cdr x)) (every text? (cdr x))) x)
    (cons (base 'begin)
          (append-map (lambda (path) (read-source-file (source-path (text->utf8 path)) fold?)) (cdr x)))))
(define-r7rs-macro 'include (include-forms #f))
(define-r7rs-macro 'include-ci (include-forms #t))

(define (source-path path)
  (if (string-prefix? "/" path) path (string-append (%directory-of source-file) path)))
(define (%directory-of path)
  (let loop ((i (string-length path)))
    (cond ((= i 0) "") ((eq? (string-ref path (- i 1)) #\/) (substring path 0 i)) (else (loop (- i 1))))))

;; All the forms of a file. Their positions are added to `source-places`.
(define (read-source-file path fold?)
  (let* ((port (%make-input path (%open-file (utf8->text path) 0) (make-string 4096 0) 0))
         (note (lambda (pair line) (identity-set! source-places pair (cons path line))))
         (reader (make-reader port note fold? '())))
    (let loop ((forms '()))
      (let ((x (%read-next reader)))
        (if (eof-object? x)
            (begin (close-input-port port) (reverse forms))
            (loop (cons x forms)))))))

(define-r7rs-macro 'syntax-error
  (lambda (x env)
    (check-length x 2)
    (r7rs-error (get-output-string
                 (fold-left (lambda (port part) (%write-datum part port (not (text? part))) (write-string " " port) port)
                            (open-output-string) (strip (cdr x))))
                x)))

;; ---- Derived forms, written as procedures ----------------------------------------------------------

;; (case key ((datum ...) body ...) ... (else body ...)), where a body can be => f
(define-r7rs-macro 'case
  (lambda (x env)
    (check-length x 3)
    (let ((key (base 'key)))
      (define (test d) (list (base (if (or (fixnum? d) (identifier? d) (char? d) (null? d)) 'eq? 'eqv?))
                             key (list (base 'quote) d)))
      (define (clause c)
        (check-length c 2)
        (cons (cond ((standard? (car c) 'else env) (base 'else))
                    (else (check-form (list? (car c)) c) (cons (base 'or) (map test (car c)))))
              (if (standard? (cadr c) '=> env)
                  (begin (check-form (= (length c) 3) c) (list (list (caddr c) key)))
                  (cdr c))))
      (list (base 'let) (list (list key (cadr x)))
            (cons (base 'cond) (map clause (cddr x)))))))

(define-r7rs-macro 'quasiquote
  (lambda (x env)
    (define (form? x name) (and (pair? x) (pair? (cdr x)) (null? (cddr x)) (standard? (car x) name env)))
    (define (constant x) (list (base 'quote) x))
    (define (nest name x depth) (list (base 'list) (constant name) (template (cadr x) depth)))
    (define (template x depth)
      (cond ((not (or (pair? x) (vector? x))) (constant x))
            ((vector? x) (list (base 'list->vector) (template (vector->list x) depth)))
            ((form? x 'unquote) (if (= depth 1) (cadr x) (nest 'unquote x (- depth 1))))
            ((form? x 'quasiquote) (nest 'quasiquote x (+ depth 1)))
            ((and (form? (car x) 'unquote-splicing) (= depth 1))
             (if (null? (cdr x))
                 (cadar x)
                 (list (base 'append) (cadar x) (template (cdr x) depth))))
            ((form? (car x) 'unquote-splicing)
             (list (base 'cons) (nest 'unquote-splicing (car x) (- depth 1)) (template (cdr x) depth)))
            ((quasi-constant? x) (constant x))
            (else (list (base 'cons) (template (car x) depth) (template (cdr x) depth)))))
    ;; Nothing that could be an unquote inside
    (define (quasi-constant? x)
      (cond ((pair? x) (and (quasi-constant? (car x)) (quasi-constant? (cdr x))))
            ((vector? x) (quasi-constant? (vector->list x)))
            (else (not (or (standard? x 'unquote env) (standard? x 'unquote-splicing env)
                           (standard? x 'quasiquote env))))))
    (check-form (and (list? x) (= (length x) 2)) x)
    (template (cadr x) 1)))

;; The values go to temporary variables first: the expressions must not see the others.
(define-r7rs-macro 'let-values
  (lambda (x env)
    (check-length x 3)
    (check-form (and (list? (cadr x)) (every (lambda (b) (and (list? b) (= (length b) 2))) (cadr x))) x)
    (let loop ((l (cadr x)) (bindings '()))
      (if (null? l)
          (cons (base 'let) (cons (reverse bindings) (cddr x)))
          (let* ((formals (caar l)) (ids (formal-names formals)) (new (map (lambda (id) (new-alias id env)) ids)))
            (list (base 'call-with-values)
                  (list (base 'lambda) '() (cadar l))
                  (list (base 'lambda) (rename-formals formals (map cons ids new))
                        (loop (cdr l) (append-reverse (map list ids new) bindings)))))))))

;; (define-values formals e): e gives a list, from which we take the values.
(define-r7rs-macro 'define-values
  (lambda (x env)
    (check-form (and (list? x) (= (length x) 3)) x)
    (let* ((all (base 'values)) (ids (formal-names (cadr x))) (new (map (lambda (id) (new-alias id env)) ids)))
      (cons (base 'begin)
            (cons (list (base 'define) all
                        (list (base 'call-with-values) (list (base 'lambda) '() (caddr x))
                              (list (base 'lambda) (rename-formals (cadr x) (map cons ids new))
                                    (cons (base 'vector) new))))
                  (map (lambda (id i) (list (base 'define) id (list (base 'vector-ref) all i)))
                       ids (iota (length ids))))))))

(define (formal-names l)
  (cond ((pair? l) (check-form (identifier? (car l)) l) (cons (car l) (formal-names (cdr l))))
        ((null? l) '())
        (else (check-form (identifier? l) l) (list l))))
(define (rename-formals l new)
  (cond ((pair? l) (cons (rename-formals (car l) new) (rename-formals (cdr l) new)))
        ((null? l) l)
        (else (cdr (assq l new)))))

;; (select clause ...) of (tower threads): see lib/threads.scm, whose `%select' does
;; the work. The names of the clauses are recognized by their spelling: they mean
;; nothing elsewhere, and a program may well have a variable `timeout'.
(define-r7rs-macro 'select
  (lambda (x env)
    (let ((chosen (base 'chosen)) (operations '()) (limit #f) (else? #f))
      (define (operation! channel value)
        (set! operations (cons (list (base 'cons) channel value) operations))
        (- (length operations) 1))
      (define (is? c name n)            ; ((name x ...) e ...) with n elements in the first list
        (and (list? (car c)) (= (length (car c)) n) (identifier? (caar c)) (eq? (identifier-symbol (caar c)) name)))
      ;; -> clause of `cond'
      (define (clause c)
        (define (when-chosen tag bindings)
          (list (list (base 'eq?) (list (base 'car) chosen) (list (base 'quote) tag))
                (cons (base 'let) (cons bindings (if (null? (cdr c)) (list (list (base 'if) #f #f)) (cdr c))))))
        (check-length c 1)
        (cond ((is? c 'receive 3)
               (when-chosen (operation! (caddr (car c)) #f) (list (list (cadr (car c)) (list (base 'cdr) chosen)))))
              ((is? c 'send 3)
               (when-chosen (operation! (cadr (car c)) (list (base 'list) (caddr (car c)))) '()))
              ((and (is? c 'timeout 2) (not limit)) (set! limit (cadr (car c))) (when-chosen 'timeout '()))
              ((and (identifier? (car c)) (eq? (identifier-symbol (car c)) 'else)) (set! else? #t) (when-chosen 'else '()))
              (else (check-form #f c))))
      (check-length x 2)
      (let ((clauses (map clause (cdr x))))
        (list (base 'let)
              (list (list chosen (list (base '%select) (cons (base 'vector) (reverse operations))
                                       (if limit (list (base 'inexact) limit) #f) else?)))
              (cons (base 'cond) clauses))))))

;; Choose the first clause that accepts the number of arguments.
(define-r7rs-macro 'case-lambda
  (lambda (x env)
    (check-length x 1)
    (let ((args (base 'args)) (n (base 'n)) (f (base 'f)))
      (list (base 'letrec)
            (list (list f
                        (list (base 'lambda) args
                              (list (base 'let) (list (list n (list (base 'length) args)))
                                    (cons (base 'cond)
                                          (append
                                           (map (lambda (clause)
                                                  (check-length clause 2)
                                                  (let ((required (required-count (car clause))))
                                                    (list (list (base (if (list? (car clause)) '= '>=)) n required)
                                                          (list (base 'apply) (cons (base 'lambda) clause) args))))
                                                (cdr x))
                                           (list (list (base 'else)
                                                       (list (base '%trap) (list (base 'quote) 'arity) f n)))))))))
            f))))
(define (required-count formals) (if (pair? formals) (+ 1 (required-count (cdr formals))) 0))

;; (define-record-type name (constructor field ...) predicate (field accessor [modifier]) ...)
;; The representation is that of define-record in lib/macros.scm. Instead of
;; (constructor field ...) we accept a name alone, for all fields, or #f.
(define-r7rs-macro 'define-record-type
  (lambda (x env)
    (check-length x 4)
    (let* ((type (if (pair? (cadr x)) (caadr x) (cadr x)))
           (constructor (caddr x)) (predicate (cadddr x))
           (fields (map (lambda (f) (if (identifier? f) (list f) f)) (cddddr x)))
           (names (map car fields)) (r (base 'r)) (v (base 'v)))
      (define (quoted x) (list (base 'quote) x))
      (define (define-it name params body) (list (base 'define) (cons name params) body))
      (define (trap name value) (list (base '%trap) (quoted name) r value))
      (define (checked body failure) (list (base 'if) (list (base '%record?) r type) body failure))
      (check-form (and (identifier? type)
                       (every (lambda (f) (and (list? f) (<= 1 (length f) 3) (every identifier? f))) fields)
                       (or (not constructor) (identifier? constructor)
                           (and (list? constructor) (every (lambda (f) (memq f names)) (cdr constructor)))))
                  x)
      `(,(base 'begin)
        (,(base 'define) ,type
         (,(base '%record) #f ,(quoted (record-name type)) ,(quoted names)))
        ,@(if constructor
              (let ((params (if (pair? constructor) (cdr constructor) names)))
                (list (define-it (if (pair? constructor) (car constructor) constructor) params
                        `(,(base '%record) ,type ,@(map (lambda (f) (if (memq f params) f #f)) names)))))
              '())
        ,@(if predicate (list (define-it predicate (list r) (list (base '%record?) r type))) '())
        ,@(apply append (map
           (lambda (f i)
             (append
              (if (pair? (cdr f))
                  (list (define-it (cadr f) (list r)
                          (checked (list (base '%record-ref) r i) (trap (cadr f) #f))))
                  '())
              (if (= (length f) 3)
                  (list (define-it (caddr f) (list r v)
                          (checked (list (base '%record-set!) r i v) (trap (caddr f) v))))
                  '())))
           fields (iota (length fields) 1)))))))

;; The type <point> is shown as point.
(define (record-name type)
  (let* ((s (symbol-name (identifier-symbol type))) (n (string-length s)))
    (if (and (> n 2) (string-prefix? "<" s) (string-suffix? ">" s)) (string->symbol (substring s 1 (- n 1))) type)))

;; (cond-expand (requirement form ...) ... [(else form ...)])
(define-r7rs-macro 'cond-expand
  (lambda (x env) (cons (base 'begin) (cond-expand-forms x))))

(define (cond-expand-forms x)
  (define (true? r)
    (let ((op (if (pair? r) (identifier-symbol (car r)) #f)))
      (check-form (or (identifier? r) (list? r)) x)
      (case op
        ((#f) (let ((s (identifier-symbol r))) (or (eq? s 'else) (if (memq s (r7:features)) #t #f))))
        ((and) (every true? (cdr r)))
        ((or) (any true? (cdr r)))
        ((not) (not (true? (cadr r))))
        ((library) (library-exists? (strip (cadr r))))
        (else (r7rs-error "bad requirement:" x)))))
  (let ((clause (find (lambda (c) (check-length c 1) (true? (car c))) (cdr x))))
    (if clause (cdr clause) '())))

;; ---- syntax-rules -----------------------------------------------------------------------------------

;; What an expression that defines syntax means: (syntax-rules ...), a macro use
;; that gives one, or the name of other syntax.
(define (syntax-meaning x env)
  (let ((x (expand-macros x env)))
    (cond ((and (pair? x) (standard? (car x) 'syntax-rules env)) (syntax-rules x env))
          ((and (identifier? x) (lookup x env)) => (lambda (meaning) (check-form (not (pair? meaning)) x) meaning))
          (else (r7rs-error "not a syntax definition:" x)))))

;; (syntax-rules [ellipsis] (literal ...) (pattern template) ...) in env -> macro
(define (syntax-rules x env)
  (let* ((custom (if (and (pair? (cdr x)) (identifier? (cadr x))) (cadr x) #f))
         (rest (if custom (cddr x) (cdr x))))
    (check-form (and (list? x) (pair? rest) (list? (car rest)) (every identifier? (car rest))) x)
    (for-each (lambda (rule) (check-form (and (list? rule) (= (length rule) 2) (pair? (car rule))) rule)) (cdr rest))
    (let ((literals (car rest)))
      (define (ellipsis? x)
        (and (identifier? x) (not (memq x literals))
             (if custom (eq? x custom) (standard? x '... env))))
      (make-macro
       (lambda (form use-env)
         (let loop ((rules (cdr rest)))
           (if (null? rules)
               (r7rs-error "no rule of the macro matches:" form)
               ;; The first element of the pattern stands for the macro.
               (let ((bindings (match-pattern (cdaar rules) (cdr form) '() literals ellipsis? env use-env)))
                 (if bindings
                     (fill-template (cadar rules) bindings ellipsis? env form)
                     (loop (cdr rules)))))))))))

;; Bindings of pattern variables are ((identifier . form) ...). Under an ellipsis
;; the form is instead a `sequence` of such forms: depth is 1, or more if they
;; are sequences themselves.
(define-record sequence depth items)

;; Match form x against pattern p. Returns the bindings found added to `bindings`, or #f.
(define (match-pattern p x bindings literals ellipsis? env use-env)
  (define (fit p x bindings)
    (cond ((identifier? p)
           (cond ((memq p literals) (and (identifier? x) (same-identifier? x use-env p env) bindings))
                 ((standard? p '_ env) bindings)
                 (else (cons (cons p x) bindings))))
          ((pair? p)
           (if (and (pair? (cdr p)) (ellipsis? (cadr p)))
               (match-ellipsis (car p) (cddr p) x bindings)
               (and (pair? x)
                    (let ((bindings (fit (car p) (car x) bindings)))
                      (and bindings (fit (cdr p) (cdr x) bindings))))))
          ((null? p) (and (null? x) bindings))
          ((vector? p) (and (vector? x) (fit (vector->list p) (vector->list x) bindings)))
          (else (and (r7:equal? p x) bindings))))
  ;; p ... and then the pattern `after`: p takes all but what `after` needs.
  (define (match-ellipsis p after x bindings)
    (let ((count (- (pairs-in x) (pairs-in after))))
      (and (>= count 0)
           (let loop ((k count) (x x) (matches '()))
             (if (> k 0)
                 (let ((m (fit p (car x) '()))) (and m (loop (- k 1) (cdr x) (cons m matches))))
                 (let ((matches (reverse matches)))
                   (fit after x
                     (append (map (lambda (v)
                                    (cons (car v)
                                          (make-sequence (+ 1 (cdr v))
                                                         (map (lambda (m) (cdr (assq (car v) m))) matches))))
                                  (pattern-variables p literals ellipsis? env))
                             bindings))))))))
  (fit p x bindings))

(define (pairs-in x) (let loop ((x x) (n 0)) (if (pair? x) (loop (cdr x) (+ n 1)) n)))

;; ((variable . number of ellipses it is under) ...)
(define (pattern-variables p literals ellipsis? env)
  (let walk ((p p) (depth 0) (l '()))
    (cond ((identifier? p) (if (or (memq p literals) (ellipsis? p) (standard? p '_ env)) l (cons (cons p depth) l)))
          ((pair? p)
           (if (and (pair? (cdr p)) (ellipsis? (cadr p)))
               (walk (car p) (+ depth 1) (walk (cddr p) depth l))
               (walk (car p) depth (walk (cdr p) depth l))))
          ((vector? p) (walk (vector->list p) depth l))
          (else l))))

;; Build the form described by a template. Identifiers that are not pattern
;; variables become aliases, one for each name.
(define (fill-template template bindings ellipsis? env form)
  (define aliases '())
  (define (rename id)
    (let ((known (assq id aliases)))
      (if known (cdr known)
          (let ((alias (new-alias id env)))
            (set! aliases (cons (cons id alias) aliases))
            alias))))
  (define (none x) #f)
  (define (fill t bindings ellipsis?)
    (cond ((identifier? t)
           (let ((binding (assq t bindings)))
             (cond ((not binding) (rename t))
                   ((sequence? (cdr binding)) (r7rs-error "a pattern variable lacks its ellipsis in a macro:" t))
                   (else (cdr binding)))))
          ((pair? t)
           (cond ((and (ellipsis? (car t)) (pair? (cdr t))) (fill (cadr t) bindings none)) ; (... ...)
                 ((and (pair? (cdr t)) (ellipsis? (cadr t)))
                  (let loop ((after (cddr t)) (depth 1))
                    (if (and (pair? after) (ellipsis? (car after)))
                        (loop (cdr after) (+ depth 1))
                        (append (repeat (car t) depth bindings ellipsis?) (fill after bindings ellipsis?)))))
                 (else (cons (fill (car t) bindings ellipsis?) (fill (cdr t) bindings ellipsis?)))))
          ((vector? t) (list->vector (fill (vector->list t) bindings ellipsis?)))
          (else t)))
  ;; The list of instances of t followed by `depth` ellipses.
  (define (repeat t depth bindings ellipsis?)
    (if (= depth 0)
        (list (fill t bindings ellipsis?))
        ;; Go through the sequences deeper than what the ellipses inside will use up.
        (let* ((inner (- depth 1))
               (driving (filter (lambda (v)
                                  (let ((b (assq (car v) bindings)))
                                    (and b (sequence? (cdr b)) (> (sequence-depth (cdr b)) (+ inner (cdr v))))))
                                (pattern-variables t '() ellipsis? env))))
          (if (null? driving) (r7rs-error "nothing to repeat with this ellipsis in a macro:" t))
          (let ((sequences (map (lambda (v) (assq (car v) bindings)) driving)))
            (let loop ((items (map (lambda (b) (sequence-items (cdr b))) sequences)))
              (cond ((every pair? items)
                     (append (repeat t inner
                                     (append (map (lambda (b l) (cons (car b) (car l))) sequences items) bindings)
                                     ellipsis?)
                             (loop (map cdr items))))
                    ((every null? items) '())
                    (else (r7rs-error "sequences of different lengths under an ellipsis:" form))))))))
  (fill template bindings ellipsis?))

;; ---- Libraries -----------------------------------------------------------------------------------------

;; name -> ((external name . meaning) ...)
(define (library-key name)
  (check-form (and (list? name) (pair? name)
                   (every (lambda (x) (or (symbol? x) (and (fixnum? x) (>= x 0)))) name))
              name)
  name)

;; The core expressions and definitions made by libraries while the forms that
;; import them were expanded, latest first.
(define library-items '())

(define loading '())                     ; files of libraries met so far

(define (note-library name) (void))      ; for the compiler: src/r7rs-specialize.scm

;; What a library exports, after loading it from its file if necessary.
(define (find-library name)
  (note-library name)
  (or (table-ref library-exports (library-key name) #f)
      (let ((path (library-path name)))
        (if (not path) (r7rs-error "library not found:" name))
        (let ((saved source-file))
          (if (member path loading) (r7rs-error "libraries that import each other:" name))
          (set! loading (cons path loading))
          (set! source-file path)
          (for-each (lambda (form)
                      (check-form (and (pair? form) (eq? (car form) 'define-library)) form)
                      (define-library form))
                    (read-source-file path #f))
          (set! source-file saved))
        (or (table-ref library-exports name #f) (r7rs-error "the file does not define this library:" name)))))

(define (library-exists? name)
  (or (table-has? library-exports (library-key name)) (if (library-path name) #t #f)))

;; (a b 1) is in a/b/1.sld, next to the main program.
(define library-root "")
(define (library-path name)
  (let ((path (string-append library-root
                             (string-join (map (lambda (x) (if (symbol? x) (symbol-name x) (number->string x))) name) "/")
                             ".sld")))
    (if (r7:file-exists? (utf8->text path)) path #f)))

;; The global variables of library (a b) are named (a b)x. No symbol of the core
;; contains a parenthesis.
;; The start of the names of a library's globals. A program with `eval` sets
;; `instance`, so that libraries loaded then do not touch those compiled into it.
(define instance "")
(define (library-prefix name)
  (string-append instance "(" (string-join (map (lambda (x) (if (symbol? x) (symbol-name x) (number->string x))) name) " ") ")"))

;; An import set -> ((name . meaning) ...)
(define (import-set x)
  (define (modifier? name) (and (eq? (car x) name) (pair? (cdr x)) (pair? (cadr x))))
  (define (entry name l) (or (assq name l) (r7rs-error "not exported by the library:" name)))
  (check-form (and (list? x) (pair? x)) x)
  (cond ((modifier? 'only)
         (let ((l (import-set (cadr x)))) (map (lambda (name) (entry name l)) (cddr x))))
        ((modifier? 'except)
         (let ((l (import-set (cadr x))))
           (for-each (lambda (name) (entry name l)) (cddr x))
           (filter (lambda (e) (not (memq (car e) (cddr x)))) l)))
        ((modifier? 'prefix)
         (check-form (= (length x) 3) x)
         (map (lambda (e) (cons (symbol-append (caddr x) (car e)) (cdr e))) (import-set (cadr x))))
        ((modifier? 'rename)
         (let ((l (import-set (cadr x))))
           (for-each (lambda (r) (check-form (and (list? r) (= (length r) 2)) x) (entry (car r) l)) (cddr x))
           (map (lambda (e) (let ((r (assq (car e) (cddr x)))) (if r (cons (cadr r) (cdr e)) e))) l)))
        (else (find-library x))))

(define (import! sets module)
  (for-each (lambda (set) (for-each (lambda (e) (bind! (car e) (cdr e) module)) (import-set set))) sets))

(define (define-library x)
  (check-length x 2)
  (let* ((name (library-key (cadr x))) (module (new-module (library-prefix name) #f)))
    (define exports '())                 ; ((internal external) ...)
    (define body '())                    ; forms, latest first
    (define (declaration d)
      (check-form (and (list? d) (pair? d)) d)
      (case (car d)
        ((export)
         (for-each (lambda (e)
                     (check-form (or (symbol? e) (and (list? e) (= (length e) 3) (eq? (car e) 'rename))) d)
                     (set! exports (cons (if (symbol? e) (list e e) (cdr e)) exports)))
                   (cdr d)))
        ((import) (import! (cdr d) module))
        ((begin) (set! body (append-reverse (cdr d) body)))
        ((include include-ci)
         (set! body (append-reverse (cdr ((include-forms (eq? (car d) 'include-ci)) d module)) body)))
        ((include-library-declarations) (for-each declaration (cdr ((include-forms #f) d module))))
        ((cond-expand) (for-each declaration (cond-expand-forms d)))
        (else (r7rs-error "bad library declaration:" d))))
    (for-each declaration (cddr x))
    (let ((items (expand-top-level (reverse body) module)))
      (table-set! library-exports name
                  (map (lambda (e)
                         (cons (cadr e)
                               (or (lookup (car e) module) (r7rs-error "exported but not defined:" (car e)))))
                       exports))
      (set! library-items (append-reverse items library-items)))))

;; ---- Top level -----------------------------------------------------------------------------------------------

;; Expand the forms of a library or program. Returns a list of core expressions
;; and definitions (define g e), as src/optimize.scm wants them.
(define (expand-top-level forms module)
  (define (define! id)
    ;; Defined again, or for the first time (perhaps replacing an import)? An
    ;; alias that is not itself defined is a new variable, whatever its name means.
    (let ((meaning (if (or (symbol? id) (assq id (module-aliases module))) (lookup id module) #f)))
      (if (and (pair? meaning) (string-prefix? (module-name module) (symbol-name (cdr meaning))))
          (cdr meaning)
          (let ((g (module-global (if (symbol? id) id
                                    (symbol-append (identifier-symbol id) "~" (number->string (alias-number id))))
                                module)))
            (bind! id (cons 'global g) module)
            g))))
  (map (lambda (item)
         (let ((e (expand-value (car item) (cdr item) module)))
           (if (car item) (list 'define (car item) e) e)))
       (scan-forms forms module define!)))

;; The forms of a program: imports, libraries, then the rest. An import may also
;; come later, as at a REPL.
(define (expand-program forms module)
  (set! enclosing-forms '())
  (let loop ((forms forms) (rest '()))
    (define (is? name) (and (pair? (car forms)) (eq? (caar forms) name) (not (lookup name module))))
    (cond ((null? forms) (expand-top-level (reverse rest) module))
          ((is? 'import) (check-length (car forms) 1) (import! (cdar forms) module) (loop (cdr forms) rest))
          ((is? 'define-library) (define-library (car forms)) (loop (cdr forms) rest))
          (else (loop (cdr forms) (cons (car forms) rest))))))

(expand-top-level r7rs-syntax base-module)

;; What the libraries known so far export: name -> ((identifier . meaning) ...)
(define (built-in-exports)
  (let ((exports (make-table)))
    (for-each (lambda (l) (table-set! exports (car l) (map (lambda (name) (cons name (lookup name base-module))) (cdr l))))
              (built-in-libraries))
    exports))
(define library-exports (built-in-exports))
