;; Breakpoints, and going on step by step; with that, `tower debug'.
;;
;; A breakpoint at a procedure is advice (lib/advice.scm), which starts a level of the
;; REPL before it passes the call on. That works for evaluated and compiled procedures.
;; ,step does the same to all procedures of the program, until the next call.
;;
;; Neither the evaluator nor compiled code know about lines. So to stop at a line of a
;; procedure, or to go through it line by line, we take its source, expand it again with a
;; call of %at-line in front of whatever starts on a new line, and have the evaluator run
;; that instead. All the rest goes on at full speed, and nothing has to be prepared.

;; ---- Running by lines ---------------------------------------------------------------------

;; The procedure called name, in a version that calls %at-line; #f if we do not have its source.
;; We keep it in the vector with the source (see src/expand.scm).
(define (by-lines name)
  (let ((source (source-of name)))
    (and source
         (let ((core (expand-by-lines name source)))
           (and (lambda-form? core) (begin (load-host-code!) (eval-core core)))))))

(define (expand-by-lines name source)
  (define (mark x line outer e)
    (if (or (eqv? line outer) (and (pair? e) (memq (car e) '(quote global lambda)))) e
        (list 'begin (list 'call '(global %at-line) (list 'quote (position-in source line)) (list 'quote x)) e)))
  (let ((lines source-lines) (file source-file) (before mark-line))
    (define (set-all! l f m) (set! source-lines l) (set! source-file f) (set! mark-line m) (set! current-line #f))
    (set-all! (vector-ref source 1) (vector-ref source 2) mark)
    (let ((core (try (lambda () (car (rename-ours (list (expand-named name (vector-ref source 0) '())))))
                     (lambda (c) (set-all! lines file before) (raise c)))))
      (set-all! lines file before)
      core)))
(define (position-in source line) (string-append (vector-ref source 2) ":" (number->string line)))

;; Sources are known by the names in the program.
(define (source-of name)
  (any (lambda (s) (and (eq? (our-name (car s)) name) (cdr s))) (table->list definition-sources)))

(define (steppable-names)                ; all procedures whose source we have
  (filter (lambda (n) (and (symbol-bound? n) (procedure? (symbol-value n))))
          (map our-name (table-keys definition-sources))))

(define line-breakpoints '())            ; (("file:line", as given to %at-line . procedure) ...)

(set-symbol-value! '%at-line
  (lambda (position x)
    (when (or (assoc position line-breakpoints) (stepping?))
      (stop (string-append "at " position ": " (%brief x 70)) '() #f))))

;; ---- Stopping -------------------------------------------------------------------------------

;; The thread that shall stop at the next line of a procedure run by lines; or #f.
(define stepping #f)
(define (stepping?) (and stepping (eq? stepping (current-thread))))

;; Go on, but stop at the next line; and, if into-calls?, at the next call.
(define (step! into-calls?)
  (set! stepping (current-thread))
  (if into-calls?
      (for-each (lambda (name) (if (not (memq name (%advised-with 'break))) (advise name (call-advice name) 'step)))
                (steppable-names))))
(define (stop-stepping!)
  (set! stepping #f)
  (for-each (lambda (name) (unadvise name 'step)) (%advised-with 'step)))

;; Start a level of the REPL here. first: frames to show in front of those on the stack.
;; Returns #f to go on; or if a value may be given instead, a list with that.
(define (stop text first value?)
  (stop-stepping!)
  (let ((frames (append first (program-frames (call/cc error-frames) 0))))
    (enter-level (string-append "stopped " text) frames (if (pair? frames) (list-head frames 1) '())
                 (not (eq? (current-thread) (place-thread here))) value? #t)))

;; Advice that stops when the procedure is called: always, or when stepping. Then we may be
;; asked to go on by lines.
(define (call-advice name)
  (lambda (next . args)
    (if (or (memq name (%advised-with 'break)) (stepping?))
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
  (cond ((and (pair? params) (pair? args))
         (cons (cons (car params) (car args)) (argument-variables (cdr params) (cdr args))))
        ((symbol? params) (list (cons params args)))
        (else '())))

;; ---- Breakpoints ----------------------------------------------------------------------------

;; At: the name of a procedure, or a symbol like prog.scm:12, or just the line, in the
;; file of the program.
(define main-file "typed")

(define (break-at! at)
  (cond ((file-and-line at) => (lambda (l) (break-at-line! (car l) (cdr l))))
        (else (let ((name (%global-procedure-name (our-name at))))
                (note-direct-calls (list name))
                (advise name (call-advice name) 'break)))))

(define (file-and-line at)               ; or #f
  (if (fixnum? at) (cons main-file at)
      (let* ((s (if (symbol? at) (symbol->string at) "")) (parts (string-split s #\:))
             (line (and (pair? (cdr parts)) (string->number (last parts)))))
        (and (fixnum? line) (cons (substring s 0 (- (string-length s) (string-length (last parts)) 1)) line)))))

;; Stop at this line, or the next one of the same procedure where something starts.
(define (break-at-line! file line)
  (define (lines source) (map cdr (vector-ref source 1)))
  (define (here? source)
    (and (same-place? (vector-ref source 2) file)
         (<= (fold-left min line (lines source)) line (fold-left max 0 (lines source)))
         (lambda-form? (expand-by-lines #f source))))
  (define (marked-lines source)
    (let ((found '()) (positions (map (lambda (l) (cons (position-in source l) l)) (delete-duplicates (lines source)))))
      (core-any? (lambda (x) (match x
                               (('call ('global '%at-line) ('quote p) _) (set! found (cons (cdr (assoc p positions)) found)) #f)
                               (_ #f)))
                 (expand-by-lines #f source))
      (sort found <)))
  (let ((found (find (lambda (s) (here? (cdr s))) (table->list definition-sources))))
    (if (not found) (error "there is no global procedure at" (string->symbol (string-append file ":" (number->string line)))))
    (let* ((name (our-name (car found))) (l (marked-lines (cdr found))) (after (filter (lambda (n) (>= n line)) l))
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
        (unadvise (our-name at) 'break)))
  (remove-lines!))
(define (same-place? full s) (or (string=? full s) (string-suffix? (string-append "/" s) full)))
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
  (print "breakpoints: " (append (%advised-with 'break) (reverse (map car line-breakpoints)))))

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
    (set! %uncaught (lambda (c)
                      (set! source-file "typed")
                      (error-level c)))
    (set! here (make-place (current-thread) 1 (lambda (x) (exit 70))))
    (listen!)
    (run path arguments))
  (define (at-start! f)
    (let ((before on-start))
      (set! on-start (lambda () (before) (or-exit (lambda (c) (print "error: " (condition->string c))) f)))))
  (define (options path arguments)
    (define (option? s) (and (string=? path s) (pair? arguments) (pair? (cdr arguments))))
    (define (option f)
      (let ((x (car (read-from-string (car arguments))))) (at-start! (lambda () (f x))))
      (options (cadr arguments) (cddr arguments)))
    (cond ((option? "-t") (option (lambda (x) (trace (our-name x)))))
          ((option? "-b") (option break-at!))
          (else (start path arguments))))
  options)

(define (prepare-debugger!)              ; the REPL needs it too
  (set! interactive? #t)                 ; see host.scm
  (set! definition-sources (make-table)))
