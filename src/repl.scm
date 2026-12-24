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
  ,load \"file\"        evaluate a file
  ,compile            turn all procedures defined so far into machine code
  ,return expression  make the call to `error' return this value
  ,q                  leave this level (or end of file: control-D)
")

(define (repl) 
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
  (define (command name)
    (case name
      ((help h) (write-string repl-help))
      ((b) (show-frames frames stdout))
      ((f) (select! (argument)))
      ((d) (describe (value (argument))))
      ((s) (let ((f (value (argument)))) (write (procedure-source f)) (newline)))
      ((m) (write (expand-once (argument))) (newline))
      ((time) (let* ((x (argument)) (start (%clock)) (v (value x)) (ns (- (%clock) start)))
                (show v)
                (print "(" (quotient ns 1000) " microseconds)")))
      ((load) (load-file (argument)))
      ((compile) (compile-definitions-here!))
      ((return) (let ((v (value (argument))))
                  (if resume (resume v) (print "there is nothing to return to"))))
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
                  (let ((x (read-with-lines stdin)))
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
  (let ((frames (program-frames (call/cc error-frames))))
    (show-frames frames stdout)
    (call/cc (lambda (return)
      (repl-level level frames return)
      (leave #t)))))

;; Of all the frames, those of the program: up to the first of ours. (The very
;; first is `error-level' itself.)
(define (program-frames l)
  (define (mine? f) (%frame-from? f '("src/repl.scm")))
  (let loop ((l (if (and (pair? l) (mine? (car l))) (cdr l) l)))
    (if (or (null? l) (mine? (car l))) '() (cons (car l) (loop (cdr l))))))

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
               (body (expand x (map (lambda (v var) (cons (car v) var)) distinct vars))))
          (load-host-code!)
          (apply (eval-core (list 'lambda #f vars #f body #f)) (map cdr distinct))))))
(define (remove-shadowed l)
  (cond ((null? l) '()) (else (cons (car l) (remove-shadowed (filter (lambda (v) (not (eq? (car v) (caar l)))) (cdr l)))))))

(define (evaluate-items l)               ; the value of the last one
  (load-host-code!)
  (fold-left (lambda (value item) (evaluate-item item)) (void) l))

(define (evaluate-item item)
  (match item
    (('define name e)
     (remember-definition! name e)
     (set-symbol-value! name (eval-core e))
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
        (load-native (map (lambda (d) (list 'define (car d) (copy-core (cadr d)))) l))
        (set! definitions (map (lambda (d) (list (car d) (cadr d) #t)) definitions))
        (print "compiled " (length l) (if (= (length l) 1) " procedure" " procedures")
               " in " (quotient (- (%clock) start) 1000000) " ms"))))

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
           (lambda () (load-native (map wrapper operations))))
          (for-each (lambda (op)
                      (let ((f (symbol-value (native-name (car op)))))
                        (if (primitive (car op)) (%add-primitive! (car op) f) (set-symbol-value! (car op) f))))
                    operations)
          (set! setters-loaded? #t)
          (set! loaded-host-code (all-host-code))))))

(define compiler-command
  "${CC:-gcc} -std=gnu23 -O2 $CFLAGS -w -fno-math-errno -shared -fPIC -fno-plt -fvisibility=hidden -ftls-model=initial-exec -DFOR_MODULE")

(define (load-native items)
  (let* ((program (compile-definitions items))
         (directory (symbol->string (%temporary-directory)))
         (file (string-append directory "/module")) (port (open-output-file (string-append file ".c"))))
    ;; For the shell: in quotes, and quotes themselves as '\\''
    (define (quoted s)
      (string-append "'" (string-append* (map (lambda (c) (if (char=? c #\') "'\\''" (string c))) (string->list s))) "'"))
    (check-program program)
    (set! include-source? #t)
    (generate-c program port #t)
    (close-output-port port)
    (let* ((status (%run-command (string-append compiler-command " -I " (quoted (string-append library-directory "../runtime/c"))
                                                " " (quoted (string-append file ".c")) " -o " (quoted (string-append file ".so"))
                                                (string-append* (map (lambda (l) (string-append " " l)) (reverse host-links))))))
           (main (if (= status 0) (%load-module (string-append file ".so")) 'gcc-failed)))
      (%run-command (string-append "rm -r " (quoted directory)))
      (if (symbol? main) (error "cannot load native code:" main) (main)))))
