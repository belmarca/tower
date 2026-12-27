;; Breakpoints, and going on step by step; with that, `tower debug'.
;;
;; A breakpoint at a procedure is advice (lib/advice.scm), which starts a level of the
;; REPL before it passes the call on. That works for evaluated and compiled procedures.
;; ,step does the same to all procedures of the program, until the next call.
;;
;; Neither the evaluator nor compiled code know about lines. So to stop at a line of a
;; procedure, or to go through it line by line, we take its source, expand it again with a
;; call of %at-line in front of whatever starts on a new line, and of %at-expression in front of the other expressions,
;; and have the evaluator run that instead. All the rest goes on at full speed, and nothing has to be prepared.

;; ---- Running by lines ---------------------------------------------------------------------

;; The definitions that a person has written, by the name of the variable. (Those made by a macro
;; consist of forms that the reader has not seen.) scope: what names mean there.
(define-record written name x lines file scope)
(define sources-known (make-table))
(define (remember-source! name x)
  (if (and (pair? x) (any (lambda (x) (and (pair? x) (assq x source-lines))) x))
      (table-set! sources-known (global-of name) (make-written name x source-lines source-file (this-state)))))

;; Modules that were compiled separately: read them when somebody asks.
(define (learn-sources! unit)
  (if (not (any (lambda (n) (eq? (module-of n) unit)) (table-keys sources-known)))
      (let ((host-code (all-host-code)))
        (unit-from-source (unit-path unit) #f)
        (set-all-host-code! host-code))))
(define (learn-all-sources!) (for-each learn-sources! (used-units)))
(define (forget-sources! unit)           ; there is a new version
  (for-each (lambda (n)
              (when (string-prefix? (string-append (symbol->string (unit-name unit)) "#") (symbol->string n))
                (table-delete! sources-known n)
                (forget-lines-of! n)))
            (table-keys sources-known)))
(define (source-of name)                 ; or #f
  (if (module-of name) (learn-sources! (module-of name)))
  (table-ref sources-known name #f))

;; The procedure called name, in a version that calls %at-line; #f if we do not have its source.
(define (by-lines name)
  (let ((source (source-of name)))
    (and source
         (let ((core (expand-by-lines source)))
           (and (lambda-form? core) (begin (load-host-code!) (eval-core core)))))))

(define (expand-by-lines source)
  (define (mark x line outer e)
    (if (and (pair? e) (memq (car e) '(quote global lambda))) e
        (with-stop-before (eqv? line outer) (position-in source line) x e)))
  (let ((lines source-lines) (file source-file) (before mark-line) (scope (this-state)))
    (define (set-all! l f m s) (set! source-lines l) (set! source-file f) (set! mark-line m) (set! current-line #f) (set-state! s))
    (define (restore!) (set-all! lines file before scope))
    (set-all! (written-lines source) (written-file source) mark (written-scope source))
    (let ((core (try (lambda () (car (resolve-names (list (expand-named (written-name source) (written-x source) '())) file)))
                     (lambda (c) (restore!) (raise c)))))
      (restore!)
      core)))
(define (with-stop-before same-line? position x e)
  (list 'begin (list 'call (list 'global (if same-line? '%at-expression '%at-line)) (list 'quote position) (list 'quote x)) e))
(define (position-in source line) (string-append (written-file source) ":" (number->string line)))

(define (steppable-names)                ; all procedures whose source we have
  (learn-all-sources!)
  (filter (lambda (n) (and (symbol-bound? n) (procedure? (symbol-value n)))) (table-keys sources-known)))

(define line-breakpoints '())            ; (("file:line", as given to %at-line . procedure) ...)

(set-symbol-value! '%at-line
  (lambda (position x)
    (if (or (assoc position line-breakpoints) (stepping?)) (stop-before position x))))
(set-symbol-value! '%at-expression (lambda (position x) (if (and stop-within-lines? (stepping?)) (stop-before position x))))
(define (stop-before position x) (stop (string-append "at " position ", before " (%brief x 70)) '() #f))

;; ---- Stopping -------------------------------------------------------------------------------

;; The thread that shall stop at the next line of a procedure run by lines, or also at the next expression and the next call; or #f.
;; While the user looks around it is #f, but the advice for calls stays: the evaluator may have the procedure of a call already,
;; and still evaluate the operands.
(define stepping #f)
(define stop-within-lines? #f)
(define (stepping?) (and stepping (eq? stepping (current-thread))))

;; Go on, but stop at the next line; or if into-calls?, at the next expression, and in calls.
(define (step! into-calls?)
  (set! stepping (current-thread))
  (set! stop-within-lines? into-calls?)
  (if into-calls?
      (for-each (lambda (name) (if (not (memq name (%advised-with 'break))) (advise name (call-advice name) 'step)))
                (steppable-names))))
(define (stop-stepping!)                 ; for good
  (set! stepping #f)
  (for-each (lambda (name) (unadvise name 'step)) (%advised-with 'step)))

;; Start a level of the REPL here. first: frames to show in front of those on the stack.
;; Returns #f to go on; or if a value may be given instead, a list with that.
(define (stop text first value?)
  (set! stepping #f)
  (let ((frames (append first (program-frames (call/cc error-frames) 0))))
    (enter-level (string-append "stopped " text) frames (if (pair? frames) (list-head frames 1) '()) value? #t)))

;; Advice that stops when the procedure is called: always, or when stepping. Then we may be
;; asked to go on by lines.
(define (call-advice name)
  (lambda (next . args)
    (if (or (memq name (%advised-with 'break)) (and stop-within-lines? (stepping?)))
        (let* ((original (%original name)) (info (or (%description original) (vector name '() '() #f #f)))
               (shown-name (symbol->string (or (vector-ref info 0) name)))
               (value (stop (string-append "at a call of " shown-name)
                            (list (make-frame info (append (argument-variables (vector-ref info 1) args)
                                                           (procedure-captured original))))
                            #t)))
          (cond (value (car value))
                ((and (stepping?) (by-lines name)) =>
                 (lambda (f)
                   (let ((v (apply f args)))
                     (if (stepping?) (stop (string-append "after the call of " shown-name ", which returns " (%brief v 70)) '() #f))
                     v)))
                (else (apply next args))))
        (apply next args))))

(define (argument-variables params args)
  (cond ((%clauses? params) (list (cons 'arguments args)))
        ((and (pair? params) (pair? args))
         (cons (cons (car params) (car args)) (argument-variables (cdr params) (cdr args))))
        ((symbol? params) (list (cons params args)))
        (else '())))

;; ---- Breakpoints ----------------------------------------------------------------------------

;; At: the name of a procedure, or a symbol like prog.scm:12, or just the line, in the
;; file of the program.
(define main-file "typed")

;; A name given to ,break or ,trace. If it means nothing here, but one module has a procedure of
;; this name, that one.
(define (procedure-meant name)
  (define (full unit) (symbol-append (unit-name unit) "#" name))
  (let ((here (if (symbol? name) (meaning name) name)))
    (if (or (not (symbol? name)) (symbol-bound? here)) here
        (match (filter symbol-bound? (map full (used-units)))
          ((there) there)
          (_ here)))))

(define (break-at! at)
  (cond ((file-and-line at) => (lambda (l) (break-at-line! (car l) (cdr l))))
        (else (let ((name (%global-procedure-name (procedure-meant at))))
                (note-direct-calls (list name))
                (advise name (call-advice name) 'break)))))

(define (file-and-line at)               ; or #f
  (if (fixnum? at) (cons main-file at)
      (let* ((s (if (symbol? at) (symbol->string at) "")) (parts (string-split s #\:))
             (line (and (pair? (cdr parts)) (string->number (last parts)))))
        (and (fixnum? line) (cons (substring s 0 (- (string-length s) (string-length (last parts)) 1)) line)))))

;; Stop at this line, or the next one of the same procedure where something starts.
(define (break-at-line! file line)
  (define (lines source) (map cdr (written-lines source)))
  (define (here? source)
    (and (same-place? (written-file source) file)
         (<= (fold-left min line (lines source)) line (fold-left max 0 (lines source)))
         (lambda-form? (expand-by-lines source))))
  (define (marked-lines source)
    (let ((found '()) (positions (map (lambda (l) (cons (position-in source l) l)) (delete-duplicates (lines source)))))
      (core-any? (lambda (x) (match x
                               (('call ('global '%at-line) ('quote p) _) (set! found (cons (cdr (assoc p positions)) found)) #f)
                               (_ #f)))
                 (expand-by-lines source))
      (sort found <)))
  (let ((found (begin (learn-all-sources!) (find (lambda (s) (here? (cdr s))) (table->list sources-known)))))
    (if (not found) (error "there is no global procedure at" (string->symbol (string-append file ":" (number->string line)))))
    (let* ((name (car found)) (l (marked-lines (cdr found))) (after (filter (lambda (n) (>= n line)) l))
           (f (and (pair? l) (by-lines name))))
      (if (not f) (error "there is nothing to stop at in" name))
      (note-direct-calls (list name))
      (let ((position (position-in (cdr found) (if (pair? after) (car after) (last l)))))
        (set! line-breakpoints (cons (cons position name) line-breakpoints))
        ;; In place of the procedure itself: inside of all other advice.
        (%add-advice! name (lambda (next . args) (apply f args)) 'lines (lambda (layer l) (append l (list layer))))))))

(define (remove-breakpoint! at)
  (let ((l (file-and-line at)))
    (if l
        (set! line-breakpoints
          (filter (lambda (b) (not (same-place? (car b) (string-append (car l) ":" (number->string (cdr l)))))) line-breakpoints))
        (unadvise (procedure-meant at) 'break)))
  (remove-lines!))
;; The names of files in modules are relative to the directory of the module.
(define (same-place? full s)
  (or (string=? full s) (string-suffix? (string-append "/" s) full) (string-suffix? (string-append "/" full) s)))
(define (remove-lines!)                  ; where there are no breakpoints left
  (for-each (lambda (n) (if (not (any (lambda (b) (eq? (cdr b) n)) line-breakpoints)) (unadvise n 'lines)))
            (%advised-with 'lines)))
(define (forget-lines-of! name)          ; it has a new definition
  (set! line-breakpoints (filter (lambda (b) (not (eq? (cdr b) name))) line-breakpoints))
  (remove-lines!))

(define (remove-all-breakpoints!)
  (set! line-breakpoints '())
  (remove-lines!)
  (for-each (lambda (n) (unadvise n 'break)) (%advised-with 'break)))

(define (show-breakpoints)
  (print "breakpoints: " (append (map %without-prefix (%advised-with 'break)) (reverse (map car line-breakpoints)))))

;; ---- tower debug [option ...] program.scm argument ... ------------------------------------------

;; Like run, a procedure that runs a program; but an error that the program does not
;; handle starts the REPL right there. Before the path may come options:
;;
;;     -t name     trace this procedure from the start
;;     -b place    stop at this procedure or line
(define (debugger run)
  (define (start path arguments)
    (set! main-file path)
    (prepare-debugger!)
    (set! open-calls? #t)
    (set! from-source? #t)
    (at-start! (lambda () (set! source-file "typed")))
    (set! %uncaught error-level)
    (set! main-place (make-place 1 (lambda (x) (exit 70))))
    (listen! (current-thread))
    (run path arguments))
  (define (at-start! f)
    (let ((before on-start))
      (set! on-start (lambda () (before) (or-exit (lambda (c) (print "error: " (condition->string c))) f)))))
  (define (options path arguments)
    (define (option? s) (and (string=? path s) (pair? arguments) (pair? (cdr arguments))))
    (define (option f)
      (let ((x (car (read-from-string (car arguments))))) (at-start! (lambda () (f x))))
      (options (cadr arguments) (cddr arguments)))
    (cond ((option? "-t") (option (lambda (x) (trace (procedure-meant x)))))
          ((option? "-b") (option break-at!))
          (else (start path arguments))))
  options)

(define (prepare-debugger!)              ; the REPL needs it too
  (set! interactive? #t)                 ; see host.scm
  (set! note-definition! remember-source!))
