;;; lazy-eval.scm -- --lazy-eval: eval, load and environments as one procedure, %eval-unit, which the back end for WebAssembly puts into a file of
;;; its own (docs/SIDE-MODULES.md). The rest of the program is compiled as with --no-eval. So the procedure may use of the program only what it
;;; can use without changing that: the variables that the program assigns, or computes, and the procedures that it already uses as values. Of all
;;; other procedures that eval may ask for, it has a copy of its own, a local variable. It puts them into the values of their symbols when it
;;; runs; the symbols it makes then, so that their names are in its file.

;; library, theirs: the definitions of the libraries; program: what runs in the program itself; evaluator: the items of eval.scm; contain: what
;; tells it about the program; names: the variables that it may be asked for. The result: the definition of %eval-unit.
(define (lazy-eval-item library theirs program evaluator contain names)
  (define definitions (make-table))      ; name -> the items that define it, the last one first
  (define reached (make-table))          ; name -> #t: the program has it
  (define as-value (make-table))         ; name -> #t: the program uses it other than by calling it
  (define assigned (make-table))
  (define locals (make-table))           ; name -> variable of %eval-unit
  (define lambdas '())                   ; its bindings, the last one first: procedures, ...
  (define others '())                    ; ... and then all that runs, in order
  (define symbols (make-table))          ; symbol -> its number: the unit makes them all at once, into one vector
  (define symbol-names '())              ; the last one first
  (define symbol-vector (new-var 'symbols))
  (define (lambda-item? x) (and (pair? x) (eq? (car x) 'lambda)))

  (define (visit x)                      ; what the program has
    (when (pair? x)
      (case (car x)
        ((global) (hashtable-need (cadr x)) (table-set! as-value (cadr x) #t))
        ((set-global!) (table-set! assigned (cadr x) #t) (hashtable-need (cadr x)) (visit (caddr x)))
        ((call) (if (and (pair? (cadr x)) (eq? (car (cadr x)) 'global)) (hashtable-need (cadr (cadr x))) (visit (cadr x)))
                (for-each visit (cddr x)))
        (else (for-each-core visit x)))))
  (define (hashtable-need name)
    (when (not (table-ref reached name #f))
      (table-set! reached name #t)
      (for-each (lambda (i) (visit (caddr i))) (table-ref definitions name '()))))

  (define (shared? name)
    (or (not (table-ref definitions name #f))
        (string-prefix? "literal:" (symbol->string name))
        (and (table-ref reached name #f)
             (or (table-ref assigned name #f) (table-ref as-value name #f)
                 (not (every (lambda (i) (lambda-item? (caddr i))) (table-ref definitions name '())))))))

  (define (local name)                   ; the variable for name, or #f: it is the program's
    (or (table-ref locals name #f)
        (if (shared? name) #f
            (let ((v (new-var name))
                  (items (reverse (table-ref definitions name '()))))
              (table-set! locals name v)
              (define-local! v (caddr (car items)))
              (for-each (lambda (i) (set! others (cons (list (new-var 'again) (list 'set-local! v (copy (caddr i) (make-identities)))) others)))
                        (cdr items))
              v))))
  ;; The copy first: what it needs comes before it among what runs.
  (define (define-local! v value)
    (let ((value (copy value (make-identities))))
      (if (lambda-item? value)
          (set! lambdas (cons (list v value) lambdas))
          (set! others (cons (list v value) others)))))

  (define (has-symbol? d)
    (cond ((symbol? d) (eq? d (string->symbol (symbol->string d))))
          ((pair? d) (or (has-symbol? (car d)) (has-symbol? (cdr d))))
          ((vector? d) (any has-symbol? (vector->list d)))
          (else #f)))
  (define (global name) (let ((v (local name))) (or v (list 'global name))))
  (define (datum d)                      ; an expression for the constant d, which mentions symbols
    (cond ((symbol? d)
           (list 'prim 'vector-ref symbol-vector
                 (list 'quote (or (table-ref symbols d #f)
                                  (let ((n (length symbol-names)))
                                    (set! symbol-names (cons (symbol->string d) symbol-names))
                                    (table-set! symbols d n)
                                    n)))))
          ((not (has-symbol? d)) (list 'quote d))
          ((pair? d) (list 'prim 'cons (datum (car d)) (datum (cdr d))))
          (else (list 'call (global 'list->vector) (datum (vector->list d))))))

  (define (copy x env)                   ; env: variable -> its new one
    (define (bound v) (let ((new (copy-var v))) (identity-set! env v new) new))
    (define (again e) (copy e env))
    (cond ((not (pair? x)) (identity-ref env x x))
          (else
           (case (car x)
             ((quote) (if (has-symbol? (cadr x)) (datum (cadr x)) x))
             ((global) (global (cadr x)))
             ((set-global!) (let ((v (local (cadr x))))
                              (if v (list 'set-local! v (again (caddr x))) (list 'set-global! (cadr x) (again (caddr x))))))
             ((set-local!) (list 'set-local! (again (cadr x)) (again (caddr x))))
             ((let letrec)
              (let* ((inits (if (eq? (car x) 'let) (map (lambda (b) (again (cadr b))) (cadr x)) #f))
                     (vars (map (lambda (b) (bound (car b))) (cadr x)))
                     (inits (or inits (map (lambda (b) (again (cadr b))) (cadr x)))))
                (list (car x) (map list vars inits) (again (caddr x)))))
             ((lambda) (match x (('lambda name params rest? body source)
                                 (let ((params (map bound params)))
                                   (list 'lambda name params rest? (again body) source)))))
             ((prim hint) (cons (car x) (cons (cadr x) (map again (cddr x)))))
             (else (cons (car x) (map again (cdr x))))))))

  (for-each (lambda (i) (if (eq? (car i) 'define) (table-set! definitions (cadr i) (cons i (table-ref definitions (cadr i) '())))))
            (append library theirs))
  ;; What the program has: what runs of it, and of the libraries what that needs.
  (for-each (lambda (i) (visit (if (eq? (car i) 'define) (caddr i) i))) program)
  (for-each (lambda (i) (cond ((not (eq? (car i) 'define)) (visit i))
                              ((not (droppable? (caddr i))) (hashtable-need (cadr i)))))
            theirs)
  ;; eval.scm's own variables are local ones, all of them.
  (for-each (lambda (i) (if (and (eq? (car i) 'define) (not (table-ref locals (cadr i) #f))) (table-set! locals (cadr i) (new-var (cadr i)))))
            evaluator)
  (for-each (lambda (i)
              (if (eq? (car i) 'define)
                  (define-local! (table-ref locals (cadr i) #f) (caddr i))
                  (let ((e (copy i (make-identities))))
                    (set! others (cons (list (new-var 'run) e) others)))))
            evaluator)
  (let* ((run (let ((f (new-var 'f)))
                (list 'lambda '%eval-run (list f) #f (list 'call f) (cons #f #f))))
         (enter (let ((p (new-var 'p)))
                  (list 'lambda '%eval-enter (list p) #f (list 'prim 'set-symbol-value! (list 'prim 'car p) (list 'prim 'cdr p)) (cons #f #f))))
         (register (map (lambda (name)
                          (let ((v (local name)))
                            (and v (cons (datum name) v))))
                        (filter (lambda (name) (table-ref definitions name #f)) names)))
         (contain (copy contain (make-identities)))
         (result (cons 'call (cons (global 'vector)
                                   (map (lambda (name) (table-ref locals name #f))
                                        '(r7:eval r7:load r7:environment r7:interaction-environment r7:scheme-report-environment r7:null-environment)))))
         ;; What calls something is a procedure of its own, and a loop runs them: after each call in a long body the rest of it would be compiled again.
         (thunks (map (lambda (b)
                        (list 'lambda '%eval-init '() #f (list 'set-local! (car b) (cadr b)) (cons #f #f)))
                      (reverse others)))
         (registrations (filter (lambda (r) r) register))
         (make-symbols (list 'set-local! symbol-vector
                             (list 'call (global 'list->vector)
                                   (list 'call (global 'map) (global 'string->symbol)
                                         (list 'call (global 'vector->list) (list 'quote (list->vector (reverse symbol-names))))))))
         (the-list (lambda (l) (fold-right (lambda (x rest) (list 'prim 'cons x rest)) (list 'quote '()) l)))
         (body (make-begin
                (list make-symbols
                      (list 'call (global 'for-each) run (the-list thunks))
                      (list 'call (global 'for-each) enter (the-list (map (lambda (r) (list 'prim 'cons (car r) (cdr r))) registrations)))
                      contain result)))
         (inner (list 'letrec (reverse lambdas) body))
         (whole (let ((seen (make-identities)))
                  (fold-left (lambda (body v) (list 'let (list (list v void-constant)) body))
                             inner
                             (cons symbol-vector
                                   (filter (lambda (v) (and (not (identity-ref seen v #f)) (begin (identity-set! seen v #t) #t)))
                                           (map car (reverse others)))))))
         (source (cons #f #f)))
    (set! wasm-lazy-unit "%eval")
    (identity-set! gambit-unit-of source wasm-lazy-unit)
    (list 'define '%eval-unit (list 'lambda '%eval-unit '() #f whole source))))
