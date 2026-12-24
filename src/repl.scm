;; Read, evaluate, print; and look around when something goes wrong.
;;
;; After an error we are still *inside* of the program: its stack is there, and
;; this loop runs on top of it. One can look at the frames, evaluate expressions
;; using the variables of a frame, and leave the level with ,q or, if the error
;; came from `error' or `raise', make that call return a value with ,return.

(define repl-help "
  expression          evaluate it (at an error level, the variables of the
                      selected frame can be used)
  ,b                  backtrace
  ,f n                select frame n, show its variables
  ,d expression       describe the value: procedures, records, anything
  ,s name             source of a procedure
  ,m expression       expand the macro call at its head, once
  ,time expression    how long does it take?
  ,trace name ...     show the calls of these procedures, and the results; without
                      a name: which ones are traced?
  ,untrace name ...   stop that; without a name: for all
  ,load \"file\"        evaluate a file
  ,compile            turn all procedures defined so far into machine code
  ,ir name            what the compiler makes of a procedure defined here:
  ,c name             its intermediate representation, and its C code
  ,return expression  make the call to `error' return this value
  ,go                 after an interruption (control-C): go on
  ,q                  leave this level (or end of file: control-D)
")

(define (repl files)                     ; loads the files first
  (set! source-file "typed")
  (set! interactive? #t)                 ; see host.scm
  (for-each load-file files)
  (write-string "Type ,help for help.\n")
  (repl-level 0 '() #f)
  (newline))

;; frames: of the program that was interrupted; resume: returns a value to it
(define (repl-level level frames resume)
  (define selected #f)
  (define (select! n)
    (if (and (fixnum? n) (<= 0 n) (< n (length frames)))
        (begin (set! selected (list-ref frames n)) (%show-frame n selected stdout))
        (print "there are " (length frames) " frames")))
  (define (value x) (evaluate x (if selected (frame-variables selected) '())))
  (define (argument) (read-with-lines stdin))
  (define (arguments) (read-from-string (read-line stdin)))    ; the rest of the line
  (define (command name)
    (case name
      ((help h) (write-string repl-help))
      ((b) (show-frames frames stdout))
      ((f) (select! (argument)))
      ((d) (describe (value (argument))))
      ((s) (pretty-print (procedure-source (value (argument))) stdout))
      ((m) (pretty-print (expand-once (argument)) stdout))
      ((time) (let* ((x (argument)) (start (%clock)) (v (value x)) (ns (- (%clock) start)))
                (show v)
                (print "(" (quotient ns 1000) " microseconds)")))
      ((trace) (let ((names (map our-name (arguments)))) (note-direct-calls names) (print "traced: " (apply trace names))))
      ((untrace) (print "traced: " (apply untrace (map our-name (arguments)))))
      ((load) (load-file (argument)))
      ((compile) (compile-definitions-here!))
      ((ir) (show-ir (argument)))
      ((c) (show-c (argument)))
      ((return) (let ((v (value (argument))))
                  (if resume (resume v) (print "there is nothing to return to"))))
      ((go) (if resume (resume (void)) (print "nothing was interrupted")))
      (else (print "unknown command, try ,help"))))
  (define (step x)
    (match x
      (('unquote name) (command name) #t)
      (_ (show (value x)) #t)))
  (if (pair? frames) (set! selected (car frames)))
  (let loop ()
    (write-string (if (= level 0) "> " (string-append (number->string level) "> ")))
    (flush-output)
    (let ((go-on?
           (call/cc
            (lambda (leave)
              (with-handler (lambda (c) (error-level c (+ level 1) leave))
                (lambda ()
                  (%on-signal 0 (lambda (n) #f))         ; while we read
                  (let ((x (read-with-lines stdin)))
                    (interruptible! (+ level 1) leave)
                    (cond ((eof-object? x) #f)
                          ((equal? x ',q) #f)
                          (else (step x))))))))))
      (if go-on? (loop) #f))))

;; Called at the point of the error, by the handler: what we return is returned
;; by the call to `error'. `leave' goes back to the previous level.
(define (error-level c level leave)
  (flush-output stdout)
  (print "error: " (condition->string c))
  (if (and (condition? c) (eq? (condition-kind c) 'read))
      (begin (read-line stdin) (leave #t)))
  (let ((frames (program-frames (call/cc error-frames) (and (condition? c) (eq? (condition-kind c) 'interrupt)))))
    (show-frames frames stdout)
    (call/cc (lambda (return)
      (%with-binding 'tracing #f          ; what is evaluated here is not part of the program
        (lambda () (repl-level level frames (if (can-return? c) return #f))))
      (leave #t)))))

;; Is there something that waits for a value? Not in a primitive that has failed.
(define (can-return? c)
  (not (and (condition? c) (not (memq (condition-kind c) '(error interrupt deadlock))))))

;; From now on, control-C starts an error level: on top of our thread, whichever
;; thread the system calls.
(define (interruptible! level leave)
  (let ((us (current-thread)))
    (define (interrupted)
      (error-level (make-condition 'interrupt "interrupted; ,go to go on" '()) level leave)
      (listen))
    (define (listen) (%on-signal 0 (lambda (n) (thread-interrupt! us interrupted))))
    (listen)))

;; Of all the frames, those of the program: up to the first of ours. The very first
;; is `error-level' itself; if this is an interruption, the next is its handler.
(define (program-frames l interruption?)
  (define (mine? f) (%frame-from? f '("src/repl.scm")))
  (define (theirs l) (if (or (null? l) (mine? (car l))) '() (cons (car l) (theirs (cdr l)))))
  (define (skip l) (if (and (pair? l) (mine? (car l))) (cdr l) l))
  (theirs (if interruption? (skip (skip l)) (skip l))))

;; Like run, a procedure that runs a program; but an error that the program does not
;; handle starts the REPL right there. Before the path may come options:
;;
;;     -t name     trace this procedure from the start
(define (debugger run)
  (define (start path arguments)
    (set! interactive? #t)
    (set! open-calls? #t)
    (set! %uncaught (lambda (c)
                      (set! source-file "typed")
                      (error-level c 1 (lambda (x) (exit 70)))))
    (interruptible! 1 (lambda (x) (exit 70)))
    (run path arguments))
  (define (at-start! f) (let ((before on-start)) (set! on-start (lambda () (before) (f)))))
  (define (options path arguments)
    (cond ((and (string=? path "-t") (pair? arguments) (pair? (cdr arguments)))
           (at-start! (lambda () (trace (our-name (string->symbol (car arguments))))))
           (options (cadr arguments) (cddr arguments)))
          (else (start path arguments))))
  options)

(define (show v) (if (not (void? v)) (begin (write-limited v stdout 20 200) (newline))))

(define (expand-once x)
  (let ((macro (and (pair? x) (symbol? (car x)) (find-macro (car x)))))
    (if macro (expand-macro macro x) x)))

;; Read, and remember where things are, for `procedure-position'.
(define (read-with-lines port)
  (set! source-lines '())
  (read-with-positions port (lambda (pair line) (set! source-lines (cons (cons pair line) source-lines)))))

;; The value of x, a definition or an expression that can use the variables given
;; as a list ((name . value) ...).
(define (evaluate x variables)
  (let ((x (if (null? variables) x (expand-head x '()))))
    (if (or (null? variables) (and (pair? x) (memq (car x) '(begin define define-macro include))))
        (evaluate-items (expand-top x #f load-items))
        (let* ((distinct (remove-shadowed variables)) (vars (map (lambda (v) (new-var (car v))) distinct))
               (body (expand-ours x (map (lambda (v var) (cons (car v) var)) distinct vars))))
          (load-host-code!)
          (eval-core (list 'let (map (lambda (var v) (list var (list 'quote (cdr v)))) vars distinct) body))))))
(define (expand-ours x env) (car (rename-ours (list (expand x env)))))
(define (remove-shadowed l)
  (cond ((null? l) '()) (else (cons (car l) (remove-shadowed (filter (lambda (v) (not (eq? (car v) (caar l)))) (cdr l)))))))

(define (evaluate-items l)               ; the value of the last one
  (load-host-code!)
  (fold-left (lambda (value item) (evaluate-item item)) (void) (rename-ours l)))

(define (evaluate-item item)
  (match item
    (('define name e)
     (remember-definition! name e)
     (set-symbol-value! name (eval-core e))
     (%renew-all-advice!)
     (void))
    (_ (eval-core item))))

(define (load-file path)
  (evaluate-items (expand-file path #f)))
(define (load-items path library?) (load-file path) '())

;; ---- Native code -----------------------------------------------------------------------

;; Procedures defined here, latest first: (name core-form compiled?)
(define definitions '())
(define (remember-definition! name e)
  (let ((old (assq name definitions)))
    (if (and old (caddr old))
        (print "note: other compiled procedures may still use the old " name "; ,compile again to update them"))
    (set! definitions (filter (lambda (d) (not (eq? (car d) name))) definitions))
    (if (lambda-form? e) (set! definitions (cons (list name e #f) definitions)))))

;; Compile them all, as one unit: then they can call each other directly.
(define (compile-definitions-here!)
  (if (null? definitions) (print "there is nothing to compile")
      (let ((l (reverse definitions)) (start (%clock)))
        (load-native (compile-definitions (definitions-to-compile)))
        (%renew-all-advice!)
        (set! definitions (map (lambda (d) (list (car d) (cadr d) #t)) definitions))
        (print "compiled " (length l) (if (= (length l) 1) " procedure" " procedures")
               " in " (quotient (- (%clock) start) 1000000) " ms"))))

;; Advice (lib/advice.scm) does not reach the calls that compiled procedures make to each other.
(define (note-direct-calls names)
  (for-each (lambda (name)
              (let ((d (assq name definitions)))
                (if (and d (caddr d))
                    (print "note: " name " is compiled; calls from procedures compiled with it are not seen"))))
            names))

;; Host code (see host.scm) is always compiled. To the evaluator, a call of a host
;; function is an operation it does not know, %host:f, or a call of a procedure of
;; the runtime. For each new one we compile a procedure that does just that, and
;; make it known. All that was typed or loaded at once goes into one module.
(define loaded-host-code (all-host-code))
(define setters-loaded? #f)

(define (load-host-code!)
  (let* ((old (car loaded-host-code))
         (new (let loop ((l host-functions)) (if (eq? l old) '() (cons (car l) (loop (cdr l))))))
         (setters (if (or setters-loaded? (and (null? new) (null? host-exports))) '() '((%host-set-type . 2) (%host-set-export . 2))))
         (operations (append setters (map (lambda (f) (cons (host-function-op f) (length (host-function-params f)))) new))))
    (define (native-name op) (symbol-append 'native op))
    (define (wrapper op)
      (let ((vars (map (lambda (i) (new-var 'x)) (iota (cdr op)))) (name (native-name (car op))))
        (list 'define name
              (list 'lambda name vars #f
                    (if (primitive (car op)) (append (list 'prim (car op)) vars) (append (list 'call (list 'global (car op))) vars))
                    (list #f 'lambda (map (lambda (v) 'x) vars) '...)))))
    (if (pair? operations)
        (begin
          (with-handler
           (lambda (c) (set-all-host-code! loaded-host-code) (raise c))
           (lambda () (load-native (compile-definitions (map wrapper operations)))))
          (for-each (lambda (op)
                      (let ((f (symbol-value (native-name (car op)))))
                        (if (primitive (car op)) (%add-primitive! (car op) f) (set-symbol-value! (car op) f))))
                    operations)
          (set! setters-loaded? #t)
          (set! loaded-host-code (all-host-code))))))

(define (definitions-to-compile)          ; copies: the compiler changes its input
  (map (lambda (d) (list 'define (car d) (copy-core (cadr d)))) (reverse definitions)))

;; ---- Looking at compiled code -------------------------------------------------------------

;; Procedures made from the one called name: itself, and name/inner ones.
(define (made-from? label name)
  (or (string=? label name) (string-prefix? (string-append name "/") label)))

;; Compile what is defined here, and give the result to f; if name is part of that.
(define (with-compiled name f)
  (if (assq name definitions)
      (f (compile-definitions (definitions-to-compile)) (symbol->string name))
      (print name " is not a procedure defined here")))

(define (show-ir name)
  (define (style x)
    (case (car x)
      ((proc) '(4 . 2))
      ((let) '(2 . 0))                    ; what follows is below, not inside
      ((do) '(1 . 0))
      ((call) '(3 . 0))
      ((if) '(1 . 4))
      ((loop) '(3 . 2))
      ((join) '(2 . 2))
      (else #f)))
  (with-compiled name
    (lambda (program name)
      (for-each (lambda (proc)
                  (if (made-from? (symbol->string (cadr proc)) name)
                      (pretty-print (ir->datum (list-head proc 6)) stdout style)))   ; without the info
                (cddr program)))))

;; In the C code, the segments of a procedure follow a comment: /* (name parameter ...) */
(define (show-c name)
  (define (comment-name line)            ; or #f
    (and (string-prefix? "/* (" line)
         (let ((space (string-index line #\space 4)) (end (or (string-index line #\) 4) 4)))
           (substring line 4 (if space (min space end) end)))))
  (with-compiled name
    (lambda (program name)
      (let ((port (open-output-string)))
        (generate-c program port #t)
        (let loop ((lines (string-split (get-output-string port) #\newline)) (ours? #f))
          (if (pair? lines)
              (let* ((made (comment-name (car lines)))
                     (ours? (if made (made-from? made name) (and ours? (not (string-prefix? "#" (car lines)))))))
                (if ours? (print (car lines)))
                (loop (cdr lines) ours?))))))))
