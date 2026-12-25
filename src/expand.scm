;; The expander: source forms -> the core language.
;;
;; It resolves names, runs macros, and rewrites n-ary arithmetic. In its output
;; every form is one of:
;;
;;   (quote d)                     x           a local variable: a `var` record
;;   (global g)                    (set-local! x e)     (set-global! g e)
;;   (if a b c)                    (begin e e ...)
;;   (let ((x e) ...) e)           (letrec ((x e) ...) e)      evaluated in order
;;   (lambda name (x ...) rest? e source)
;;   (prim op e ...)               (call f e ...)
;;   (specialized e)               (hint kind e ...)           until specialize.scm has seen them

;; ---- Variables ------------------------------------------------------------------

;; Every binding gets its own record, so later passes never worry about names
;; and can keep notes in the fields.
(define-record var
  name id
  refs          ; number of references       (count pass)
  sets          ; number of assignments      (count pass)
  value         ; what it is bound to, or a replacement; varies by pass
  info          ; for the pass or back end currently running
  type)         ; types.scm

(define var-counter 0)
(define (new-var name)
  (set! var-counter (+ var-counter 1))
  (make-var (without-number name) var-counter 0 0 #f #f #f))
(define (copy-var x) (new-var (var-name x)))
(define (constant? x) (and (pair? x) (eq? (car x) 'quote)))

;; What `gensym` was given, for one of its symbols. Its number tells how many macros were used before:
;; in the C, a line more at the start of a program would change all that follows.
(define (without-number name)             ; or #f
  (define s (if name (symbol->string name) ""))
  (define end (let loop ((i (string-length s))) (if (and (> i 0) (char-numeric? (string-ref s (- i 1)))) (loop (- i 1)) i)))
  (if (or (= end 0) (= end (string-length s)) (eq? name (string->symbol s))) name (make-symbol (substring s 0 end))))

;; ---- Error messages ----------------------------------------------------------------

;; Line of each pair of the top-level form being compiled: ((pair . line) ...)
(define source-lines '())
(define source-file "")

;; The form being expanded, and those around it, innermost first. If a macro has made
;; it, the first of them that has a line.
(define enclosing '())

(define (syntax-error message form) (error (string-append (place (cons form enclosing) source-file source-lines) ": " message) form))
(define (place forms file lines)
  (let ((at (any (lambda (x) (assq x lines)) forms)))
    (if at (string-append file ":" (number->string (cdr at))) file)))

;; Where the program mentions global variables, for warnings (see compile.scm):
;; #(name number-of-arguments enclosing source-file source-lines); #f if it is not called,
;; set! if it is assigned
(define global-uses '())
(define note-uses? #f)
(define (note-use! name nargs)
  (if note-uses? (set! global-uses (cons (vector name nargs enclosing source-file source-lines) global-uses))))

;; A macro of the library or a core form that gets something that no program should contain does
;; not check that: something fails inside of it. Then say where in the program. The handler is
;; that of a whole top-level form; the innermost form with a line is what the user wrote.
(define (saying-where thunk)
  (with-handler
   (lambda (c)
     (if (and (condition? c) (pair? enclosing) (not (memq (condition-kind c) '(error read file syntax interrupt memory deadlock))))
         (let ((form (or (find (lambda (x) (assq x source-lines)) enclosing) (last enclosing))))
           (error (string-append (place (list form) source-file source-lines) ": bad "
                                 (if (pair? form) (string-append (%brief (short-names (car form)) 30) ": ") "")
                                 (condition->string c) " in " (%brief (short-names form) 60))))
         (raise c)))
   thunk))

(define (check-syntax ok? form)
  (if (not ok?) (syntax-error "bad syntax" form)))

;; ---- Macros --------------------------------------------------------------------------

;; name -> procedure, or (params body ...) until it is first used.
(define macro-table (make-table))

;; Macros run while compiling, and may call functions defined in the program.
;; Such a function gets a second life at compile time, under the global name
;; `macro:f` so that it cannot clobber one of the compiler's own functions.
(define macro-helpers (make-table))      ; name -> source; or a procedure returning the core form
(define helper-prefix "macro:")

;; What src/modules.scm adds.
(define imports (make-table))            ; name -> its name in the module that defines it
(define top-forms (make-table))          ; name -> procedure from a top-level form to a list of core forms
(define (note-macro! name source) #f)    ; called for each macro of the program
(define (note-definition! name x) #f)    ; and for each definition, for src/debugger.scm

(define (register-macro! name procedure) (table-set! macro-table name procedure))

(define (find-macro name)
  (let ((m (table-ref macro-table name #f)))
    (if (pair? m)
        (let ((p (in-its-file name (lambda () (eval-at-compile-time (cons 'lambda m) name)))))
          (table-set! macro-table name p)
          p)
        m)))

;; Macros are expanded when they are first used. Their frames in the REPL should show where they are from.
(define macro-places (make-table))       ; name -> (source-file . source-lines)
(define (in-its-file name thunk)
  (let ((place (table-ref macro-places name #f)) (file source-file) (lines source-lines))
    (define (set-place! file lines) (set! source-file file) (set! source-lines lines))
    (if place (set-place! (car place) (cdr place)))
    (let ((result (thunk)))
      (set-place! file lines)
      result)))

(define (eval-at-compile-time form . name)
  (let ((outside low-level?))
    (set! low-level? #f)                 ; macros are not, even if we met this one there
    (let ((code (link-helpers (expand-named (if (pair? name) (car name) #f) form '()))))
      (set! low-level? outside)
      (eval-core code))))

(define (link-helpers x)
  (cond ((not (pair? x)) x)
        ((eq? (car x) 'quote) x)
        ((and (eq? (car x) 'global) (table-ref macro-helpers (cadr x) #f))
         (list 'global (macro-helper (cadr x))))
        ((and (eq? (car x) 'global) (table-ref imports (cadr x) #f))
         (imported-helper (cadr x) source-file))
        ((and (eq? (car x) 'set-global!) (table-ref macro-helpers (cadr x) #f))
         (list 'set-global! (macro-helper (cadr x)) (link-helpers (caddr x))))
        ((eq? (car x) 'lambda)
         (match x (('lambda name params rest? body source)
                   (list 'lambda name params rest? (link-helpers body)
                         (if (pair? source) (list (car source)) #f)))))       ; its position will do
        (else (cons (link-helpers (car x)) (link-helpers (cdr x))))))

(define (imported-helper name where)
  (error (string-append where ": a macro cannot use a variable of another module while it runs; include that file:") name))

(define (macro-helper name)
  (let ((alias (symbol-append helper-prefix name)) (helper (table-ref macro-helpers name #f)))
    (if (not (symbol-bound? alias))
        (begin
          (set-symbol-value! alias #f)   ; stops the recursion
          (set-symbol-value! alias (if (procedure? helper) (eval-core (link-helpers (helper))) (eval-at-compile-time helper)))))
    alias))

;; ---- Lines ---------------------------------------------------------------------------------

;; Lines are not part of the core language. But if this is set, to a procedure (mark x line
;; outer e), then e, what x became, is replaced by what that returns, for each pair x. line is
;; that of x, outer that of the expression around it, or #f. The debugger does so, to run
;; a procedure line by line (src/debugger.scm), and the profiler.
(define mark-line #f)
(define current-line #f)                 ; that of the expression around

(define (expand-marked x env)
  (let* ((at (assq x source-lines)) (outer current-line) (line (if at (cdr at) outer)))
    (set! current-line line)
    (let ((e (expand-form x env)))
      (set! current-line outer)
      (if line (mark-line x line outer e) e))))

;; For the profiler (src/profile.scm): (begin (prim %line '"file:line") call), for all calls outside
;; of the library. That makes no code. It adds the line to the description of the place that
;; the call returns to. See simplify-marked and lower.
(define (mark-call x line outer e)
  (if (and (pair? e) (eq? (car e) 'call) (not (string-prefix? "lib/" source-file)))
      (list 'begin (list 'prim '%line (list 'quote (string-append source-file ":" (number->string line)))) e)
      e))
(define (marked-call? x)
  (and (pair? x) (eq? (car x) 'begin) (pair? (cadr x)) (eq? (car (cadr x)) 'prim) (eq? (cadr (cadr x)) '%line)))
(define (without-marks x) (if (marked-call? x) (without-marks (caddr x)) (map-core without-marks x)))

;; ---- Expressions ------------------------------------------------------------------------

;; env: ((name . var) ...). A local variable shadows macros and core forms.
(define (expand x env)
  (cond ((symbol? x) (expand-name x env))
        ((pair? x)
         (let ((outside enclosing))
           (set! enclosing (cons x outside))
           (let ((e (if (and mark-line (not low-level?)) (expand-marked x env) (expand-form x env))))
             (set! enclosing outside)
             e)))
        ((null? x) (syntax-error "() is not an expression, quote it" x))
        (else (list 'quote x))))

(define (expand-form x env)
  (let ((head (car x)))
    (if (and (symbol? head) (not (assq head env)))
        (let ((form (table-ref core-forms head #f)))
          (if form
              (if (and announcing? (memq head '(if set!))) (add-position (form x env) x) (form x env))
              (let ((macro (find-macro head)))
                (if macro
                    (expand (expand-macro macro x) env)
                    (expand-call x env)))))
        (expand-call x env))))

(define (expand-macro macro x)
  (check-syntax (list? x) x)
  (if (and (pair? taken) (library-macro? (car x)))
      (expand-with taken macro (cdr x))
      (apply macro (cdr x))))

;; ---- Definitions with the name of a macro ---------------------------------------------------------

;; At top level, too, the later definition wins, from there on, also over a macro of the library
;; or of a module. But their macros go on using what they always did: after a program has defined
;; `when', the library's macro has another symbol that looks the same, and its macros expand to
;; that. Those of a module m expand to m#name, if name is something else here (see `theirs'
;; in modules.scm).
(define taken '())                       ; ((when . that symbol) ...)
(define long-names '())                     ; ((m#name . name) ...), as far as they were needed
(define library-names #f)                ; (macro-table . user-globals) without the program's; or #f
(define (of-library? name) (and library-names (table-ref (car library-names) name #f) #t))
(define (library-macro? name)
  (if (assq name taken) #f (or (of-library? name) (any (lambda (t) (eq? (cdr t) name)) taken))))

;; The file defines this name, as a macro or as something else; or imports it.
(define (take-name! name macro?)
  (if (table-ref core-forms name #f) (syntax-error "cannot redefine a core form:" name))
  (when (and (of-library? name) (not (assq name taken)))
    ;; Macros not used so far are still source, in which names have the library's meaning.
    (if (null? taken) (for-each (lambda (e) (find-macro (car e))) (table->list (car library-names))))
    (let ((alias (make-symbol (symbol->string name))))
      (table-set! macro-table alias (find-macro name))
      (set! taken (cons (cons name alias) taken))))
  (when (not macro?)
    (table-delete! macro-table name)
    (forget-macro! name)))
(define (forget-macro! name) (void))     ; see modules.scm

;; Apply a macro to which some names mean something else than to the program: names is
;; ((name . full name) ...). In its operands, it gets others in their place: uninterned symbols
;; that look the same. So those left in the expansion are its own.
(define (expand-with names macro operands)
  (define ours (map (lambda (n) (cons (car n) (make-symbol (symbol->string (car n))))) names))
  (define copies '())                    ; ((copy . original) ...): the original has a line
  (define (rebuilt x a d) (if (and (eq? a (car x)) (eq? d (cdr x))) x (cons a d)))
  (define (hide x)
    (cond ((assq x ours) => cdr)
          ((pair? x)
           (let ((new (rebuilt x (hide (car x)) (hide (cdr x)))))
             (if (not (eq? new x)) (set! copies (cons (cons new x) copies)))
             new))
          (else x)))
  ;; Where in x are these symbols? #f: nowhere, so x is not worth a search among the copies.
  (define (places x)
    (if (pair? x)
        (let ((a (places (car x))) (d (places (cdr x)))) (if (or a d) (cons a d) #f))
        (any (lambda (o) (eq? (cdr o) x)) ours)))
  (define (show x places quoted?)
    (cond ((and places (assq x copies)) => cdr)
          ((pair? x)
           (let ((quoted? (or quoted? (eq? (car x) 'quote))))
             (rebuilt x (show (car x) (and places (car places)) quoted?) (show (cdr x) (and places (cdr places)) quoted?))))
          (places (car (find (lambda (o) (eq? (cdr o) x)) ours)))
          ((and (not quoted?) (assq x names)) => cdr)
          (else x)))
  (let ((new (apply macro (hide operands)))) (show new (places new) #f)))

;; Some of these names turn out to be data, as in (case x ((when) ...)).
(define (short-names x)
  (cond ((and (null? taken) (null? long-names)) x)
        ((pair? x)
         (let ((a (short-names (car x))) (d (short-names (cdr x)))) (if (and (eq? a (car x)) (eq? d (cdr x))) x (cons a d))))
        ((not (symbol? x)) x)
        ((assq x long-names) => cdr)
        ((find (lambda (t) (eq? (cdr t) x)) taken) => car)
        (else x)))

(define (expand-name x env)
  (let ((local (assq x env)))
    (cond (local (cdr local))
          ((or (table-ref core-forms x #f) (table-ref macro-table x #f))
           (syntax-error "this is syntax, not a variable" x))
          (low-level? (syntax-error "a low-level procedure has only its own variables, not" x))
          (else
           (primitive-of x x)            ; an error, if it is on words
           (note-use! x #f)
           (list 'global x)))))

(define (expand-all l env) (map (lambda (x) (expand x env)) l))

(define (expand-call x env)
  (check-syntax (list? x) x)
  (let ((op (car x)))
    ;; (apply f a b l) is (apply f (cons a (cons b l)))
    (if (and (eq? op 'apply) (not (assq op env)) (not (table-ref user-globals op #f)) (> (length x) 3))
        (set! x (list 'apply (cadr x)
                      (let loop ((l (cddr x))) (if (null? (cdr l)) (car l) (list 'cons (car l) (loop (cdr l))))))))
    (let ((e (cond ((and low-level? (eq? op 'not) (not (assq op env)) (= (length x) 2))     ; elsewhere, a procedure
                    (list 'if (expand (cadr x) env) ''#f ''#t))
                   ((and (symbol? op) (not (assq op env)) (primitive-of op x)) =>
                    (lambda (op) (expand-primitive op x (expand-all (cdr x) env))))
                   (else (cons 'call (cons (expand-operator op x env) (expand-all (cdr x) env)))))))
      (if (and announcing? (not low-level?)) (add-step e x) e))))      ; see steps.scm

;; The operation that op stands for in the call x, or #f. Operations made with define-primitive
;; (low.scm) belong to a module, like variables. In low-level procedures there are others than
;; elsewhere, and there is nothing else to call.
(define (primitive-of op x)
  (let* ((library? (in-library? source-file)) (name (if library? op (table-ref imports op op)))
         (ours? (table-ref user-globals op #f)) (p (if ours? #f (find-low-procedure name)))
         (low (and p (or (not library?) (in-library? (low-procedure-file p))) name)))
    (cond (low-level?
           (or low (if (low-operation? op) op #f)
               (syntax-error "low-level procedures can only call operations on words and each other:" x)))
          (low (if (op-flag? low 'low) (syntax-error "words are only for low-level procedures:" x) low))
          (else (and (not p) (not ours?) (primitive op) (not (op-flag? op 'low)) op)))))
(define low-level? #f)                   ; is this the body of a low-level procedure?

(define (expand-operator op x env)
  (cond ((or (not (symbol? op)) (assq op env)) (expand op env))
        ((memq op '(define-syntax let-syntax letrec-syntax define-record-type define-values))
         (syntax-error (string-append "`" (symbol->string op) "' is for R7RS programs, which start with an (import ...)") x))
        (else
         (if (eq? op 'specialize) (set! to-specialize? #t))
         (note-use! op (- (length x) 1))
         (list 'global op))))

;; Programs may define a global with the name of a primitive, which wins.
(define user-globals (make-table))

;; ---- Primitives and n-ary arithmetic -----------------------------------------------------

(define (expand-primitive op x args)
  (let ((n (length args)) (expected (primitive-args (primitive op))))
    (cond ((or (not expected) (= n expected)) (cons 'prim (cons op args)))
          ((memq op '(+ * bitwise-or bitwise-xor bitwise-and))
           (cond ((= n 0) (list 'quote (case op ((*) 1) ((bitwise-and) -1) (else 0))))
                 ((= n 1) (list 'prim op (car args) (list 'quote (case op ((*) 1) ((bitwise-and) -1) (else 0)))))
                 (else (fold-operands op args))))
          ((memq op '(- /))
           (cond ((= n 0) (syntax-error "missing operands" x))
                 ((= n 1)                ; (- x) is not (- 0 x) if x is 0.
                  (if (eq? op '-) (list 'prim '%negate ''-1 (car args)) (list 'prim '/ ''1 (car args))))
                 (else (fold-operands op args))))
          ((memq op '(= < > <= >=))
           (if (< n 2) (syntax-error "missing operands" x) (chain-comparison op args)))
          (else (syntax-error (string-append "wrong number of operands for "
                                             (symbol->string op)) x)))))

(define (fold-operands op args)
  (fold-left (lambda (acc arg) (list 'prim op acc arg))
             (list 'prim op (car args) (cadr args))
             (cddr args)))

;; (< a b c) evaluates all its operands once, then compares pairwise.
(define (chain-comparison op args)
  (let* ((vars (map (lambda (a) (new-var 'operand)) args))
         (body (let loop ((v vars))
                 (let ((test (list 'prim op (car v) (cadr v))))
                   (if (null? (cddr v)) test
                       (list 'if test (loop (cdr v)) ''#f))))))
    (list 'let (map list vars args) body)))

;; ---- Core forms ----------------------------------------------------------------------------

(define core-forms (make-table))
(define (define-core-form name f) (table-set! core-forms name f))

(define void-constant '(prim void))

(define-core-form 'quote
  (lambda (x env)
    (check-syntax (= (length x) 2) x)
    (let ((datum (short-names (cadr x)))) (if (not (eq? datum (cadr x))) (set! x (list 'quote datum))))
    (if (and (pair? (cadr x)) (not (string-prefix? "lib/" source-file)))
        (set! quoted-lines
              (cons (cons (cadr x)
                          (cons source-file
                                ;; A program in another language: its lines are counted from
                                ;; the one where the text begins.
                                (if (eq? (cadr x) (car (%program-places)))
                                    (map (lambda (p) (cons (car p) (+ (cdr p) (- (enclosing-line) 1)))) (cdr (%program-places)))
                                    source-lines)))
                    quoted-lines)))
    x))
(define (enclosing-line) (or (any (lambda (x) (let ((at (assq x source-lines))) (if at (cdr at) #f))) enclosing) 1))
;; Where constants come from, for specialize.scm: ((datum file (pair . line) ...) ...)
(define quoted-lines '())

;; (include-string "file"): what is in the file, now, as a constant.
(define-core-form 'include-string
  (lambda (x env)
    (check-syntax (and (= (length x) 2) (string? (cadr x)) (not (string=? (cadr x) ""))) x)
    (let ((path (included-path (cadr x))))
      (list 'quote (try (lambda () (let ((text (read-file path))) (note-source! path text #f) text))
                        (lambda (c) (syntax-error (condition->string c) x)))))))

(define-core-form 'if
  (lambda (x env)
    (match x
      ((_ a b)   (list 'if (expand a env) (expand b env) void-constant))
      ((_ a b c) (list 'if (expand a env) (expand b env) (expand c env)))
      (_ (syntax-error "bad if" x)))))

(define-core-form 'set!
  (lambda (x env)
    (check-syntax (and (= (length x) 3) (symbol? (cadr x))) x)
    (let ((local (assq (cadr x) env)) (value (expand (caddr x) env)))
      (if local
          (list 'set-local! (cdr local) value)
          (begin (note-use! (cadr x) 'set!) (list 'set-global! (cadr x) value))))))

(define-core-form 'begin
  (lambda (x env)
    (check-syntax (pair? (cdr x)) x)
    (make-begin (expand-all (cdr x) env))))

(define (make-begin l) (if (null? (cdr l)) (car l) (cons 'begin l)))

(define-core-form 'lambda
  (lambda (x env)
    (check-syntax (and (list? x) (>= (length x) 3)) x)
    (expand-lambda #f (cadr x) (cddr x) env x)))

(define (expand-lambda name params body env source)
  (let loop ((p params) (names '()))
    (cond ((pair? p)
           (check-syntax (symbol? (car p)) source)
           (loop (cdr p) (cons (car p) names)))
          (else
           (check-syntax (or (null? p) (symbol? p)) source)
           (let* ((names (reverse (if (null? p) names (cons p names))))
                  (vars (map new-var names)) (line current-line))
             (check-distinct names source)
             (set! current-line #f)      ; the body starts anew
             (let ((body (expand-body body (append (map cons names vars) env) source)))
               (set! current-line line)
               (list 'lambda (without-number name) vars (not (null? p)) body (cons (source-position source) source))))))))

;; "file:line" of a (lambda ...) form, or #f. For one made by `define`, the reader
;; knows nothing: then it is the position of the first part it does know.
(define (source-position source)
  (let ((at (or (any (lambda (x) (and (pair? x) (assq x source-lines))) (cons source (cddr source)))
                (and (pair? source-lines) (last source-lines)))))  ; made by a macro: where the form is
    (and at (string-append source-file ":" (number->string (cdr at))))))

;; Name a lambda after the variable it is bound to: for people reading
;; backtraces and generated code.
(define (expand-named name x env)
  (let ((e (expand x env)))
    (match e
      (('lambda #f params rest? body source) (list 'lambda (without-number name) params rest? body source))
      (_ e))))

(define-core-form 'let
  (lambda (x env)
    (check-syntax (and (list? x) (>= (length x) 3)) x)
    (if (symbol? (cadr x))
        (expand-named-let x env)
        (let ((bindings (cadr x)))
          (check-bindings bindings x)
          (if (null? bindings)
              (expand-body (cddr x) env x)
              (let* ((values (map (lambda (b) (expand-named (car b) (cadr b) env)) bindings))
                     (vars (map (lambda (b) (new-var (car b))) bindings)))
                (list 'let (map list vars values)
                      (expand-body (cddr x) (append (map cons (map car bindings) vars) env) x))))))))

(define (check-bindings bindings x)
  (check-syntax (and (list? bindings)
                     (let loop ((b bindings))
                       (or (null? b)
                           (and (pair? (car b)) (symbol? (caar b)) (pair? (cdar b)) (null? (cddar b))
                                (loop (cdr b))))))
                x)
  (check-distinct (map car bindings) x))

;; The names of variables bound at the same time.
(define (check-distinct names form)
  (when (pair? names)
    (if (memq (car names) (cdr names))
        (syntax-error (string-append "two variables with the name `" (symbol->string (car names)) "' in") form))
    (check-distinct (cdr names) form)))

(define (expand-named-let x env)
  (let ((name (cadr x)) (bindings (caddr x)) (body (cdddr x)))
    (check-bindings bindings x)
    (check-syntax (pair? body) x)
    (let* ((inits (expand-all (map cadr bindings) env))      ; outside the scope of `name`
           (loop (new-var name)))
      (list 'letrec
            (list (list loop (expand-lambda name (map car bindings) body
                                            (cons (cons name loop) env) x)))
            (cons 'call (cons loop inits))))))

(define-core-form 'letrec
  (lambda (x env)
    (check-syntax (and (list? x) (>= (length x) 3)) x)
    (check-bindings (cadr x) x)
    (expand-letrec (cadr x) (cddr x) env x)))

(define (expand-letrec bindings body env x)
  (check-distinct (map car bindings) x)
  (let* ((vars (map (lambda (b) (new-var (car b))) bindings))
         (env (append (map cons (map car bindings) vars) env)))
    (list 'letrec
          (map (lambda (v b) (list v (expand-named (car b) (cadr b) env))) vars bindings)
          (expand-body body env x))))

;; A body: definitions (possibly made by macros), then expressions. A name
;; defined so far hides the macro of that name: `scope` is env with such names,
;; whose variables do not exist yet.
(define (expand-body body env x)
  (let loop ((forms body) (bindings '()) (scope env))
    (check-syntax (and (pair? forms) (list? forms)) x)
    (let ((form (expand-head (car forms) scope)))
      (cond ((and (pair? form) (eq? (car form) 'define) (not (assq 'define scope)))
             (let ((binding (normalize-define form)))
               (loop (cdr forms) (cons binding bindings) (cons (cons (car binding) #f) scope))))
            ((and (pair? form) (eq? (car form) 'begin) (not (assq 'begin scope))
                  (pair? (cdr form)) (pair? (cdr forms)))
             (loop (append (cdr form) (cdr forms)) bindings scope))
            ((null? bindings) (make-begin (expand-all (cons form (cdr forms)) env)))
            (else (expand-letrec (reverse bindings) (cons form (cdr forms)) env x))))))

;; Expand macros until the head of the form is not a macro.
(define (expand-head x env)
  (if (and (pair? x) (symbol? (car x)) (not (assq (car x) env)) (not (table-ref core-forms (car x) #f)))
      (let ((macro (find-macro (car x))))
        (if macro
            (let ((outside enclosing))
              (set! enclosing (cons x outside))
              (let ((new (expand-head (expand-macro macro x) env)))
                (set! enclosing outside)
                new))
            x))
      x))

;; (define (f . params) body ...) or (define x e)  ->  (name expression)
(define (normalize-define x)
  (check-syntax (and (list? x) (>= (length x) 3)) x)
  (cond ((pair? (cadr x))
         (check-syntax (symbol? (caadr x)) x)
         (list (caadr x) (cons 'lambda (cons (cdadr x) (cddr x)))))
        (else
         (check-syntax (and (symbol? (cadr x)) (null? (cdddr x))) x)
         (cdr x))))

(for-each
 (lambda (name)
   (define-core-form name
     (lambda (x env) (syntax-error "only allowed at the start of a body or at top level" x))))
 '(define define-macro include))

;; Partial evaluation, see specialize.scm: (specialized e), and hints for it. Without the %,
;; they are macros (lib/macros.scm).
(define to-specialize? #f)               ; has there been anything for specialize.scm?
(define-core-form '%specialized
  (lambda (x env)
    (set! to-specialize? #t)
    (check-syntax (= (length x) 2) x) (list 'specialized (expand (cadr x) env))))
(define (define-hint name kind)
  (define-core-form name (lambda (x env) (set! to-specialize? #t) (cons 'hint (cons kind (expand-all (cdr x) env))))))
(define-hint '%as-known 'known)
(define-hint '%as-unknown 'unknown)
(define-hint '%as-named 'named)

;; ---- Programs ----------------------------------------------------------------------------------

;; Expand one top-level form. Returns a list of core forms in which a
;; definition is (define g e). `library?` forms do not count as the user's own.
;; read-forms expands an included file.
(define (expand-top form library? read-forms)
  (let ((outside enclosing))
    (set! enclosing (list form))
    (let ((new (saying-where (lambda () (expand-top-form form library? read-forms)))))
      (set! enclosing outside)
      new)))
(define (expand-top-form form library? read-forms)
  (if (and announcing? (pair? form) (eq? (car form) 'define-record)) (register-accessors! form))
  (let ((form (expand-head form '())))
    (match form
      (('begin . forms)
       (append-map (lambda (f) (expand-top f library? read-forms)) forms))
      (('define-macro (name . params) . body)
       (if (not library?) (take-name! name #t))
       (table-set! macro-table name (cons params body))
       (table-set! macro-places name (cons source-file source-lines))
       (if (not library?) (note-macro! name (cons params body)))
       '())
      (('define-macro . _) (syntax-error "bad define-macro" form))
      (('include path) (read-forms path library?))
      (('define-wrapper . rest)           ; lib/wrappers.scm: primitives as procedures
       (list (expand-definition (normalize-define form))))
      (('define . rest)
       (let ((d (normalize-define form)))
         (if (or (primitive (car d)) (find-low-procedure (table-ref imports (car d) #f)) (eq? (car d) 'apply))
             (table-set! user-globals (car d) #t))
         (if (not library?) (begin (take-name! (car d) #f) (table-set! macro-helpers (car d) (cadr d)) (note-definition! (car d) (cadr d))))
         (list (expand-definition d))))
      (((? symbol? name) . _)
       ;; Not if the program has a procedure of this name.
       (when (and (not library?) (table-ref top-forms name #f) (not (table-ref macro-helpers name #f))))
       ((table-ref top-forms name #f) form))
      (_ (list (expand form '()))))))

(define (expand-definition d)
  (list 'define (car d) (expand-named (car d) (cadr d) '())))
