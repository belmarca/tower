;; Native code in this process: for `tower run', and for ,compile in the REPL.
;;
;; This compiler contains the whole library, compiled. So to run a program we only
;; compile the program itself, as a module, and load it: that takes a fraction of a
;; second, where an executable takes several. Calls to library procedures that were
;; not inlined go through global variables; other than that, the code is the same.

;; ---- Loading a module ---------------------------------------------------------------------

(define compiler-command
  "${CC:-gcc} -std=gnu23 -O2 $CFLAGS -w -fno-math-errno -shared -fPIC -fno-plt -fvisibility=hidden -ftls-model=initial-exec -DFOR_MODULE")

;; Compile the IR to a shared object, load it, and run its top-level expressions.
(define (load-native program) ((native-code program)))

;; The same, but return a procedure that runs them.
(define (native-code program)
  (let* ((directory (symbol->string (%temporary-directory)))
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
      (if (symbol? main) (error "cannot load native code:" main) main))))

;; ---- tower run program.scm argument ... -----------------------------------------------------

;; Names that the program defines and we use too get a prefix, in the program. Here
;; we cannot do it the other way around, as `separate-names' does: the library is
;; already there. Names starting with % belong to the system, and are replaced.
(define (compile-program path)
  (let* ((program (expand-file path #f))
         (ours (filter (lambda (n) (and (symbol-bound? n) (not (string-prefix? "%" (symbol->string n)))))
                       (defined-names program))))
    (set! renamed-names (cons 'command-line ours))
    (compile-definitions (rename-ours program))))

(define renamed-names '())               ; of the program that is running
(define (rename-ours items) (rename-globals items renamed-names "run:"))
(define (our-name name) (if (memq name renamed-names) (string->symbol (string-append "run:" (symbol->string name))) name))

(define (on-start) #f)                  ; called when the program is compiled and loaded

;; A procedure to run the program in a file with some arguments. compile-program:
;; path -> IR, in which the variable `command-line' has another name; it is set to
;; the procedure (command-line path arguments).
(define (program-runner compile-program report name command-line)
  (lambda (path arguments)
    (set-symbol-value! name (lambda () (command-line path arguments)))
    (let ((main (or-exit report (lambda () (native-code (compile path compile-program report))))))
      (on-start)
      (main)                            ; error-frames knows that the program's stack starts here
      (exit 0))))
