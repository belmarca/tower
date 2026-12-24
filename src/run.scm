;; tower run program.scm argument ...
;;
;; This compiler contains the whole library, compiled. So to run a program we only
;; compile the program itself, as a module, and load it into this process: that
;; takes a fraction of a second where an executable takes several. Calls to
;; library procedures that were not inlined go through global variables; other
;; than that, the code is the same.

;; Names that the program defines and we use too get a prefix, in the program. Here
;; we cannot do it the other way around, as `separate-names' does: the library is
;; already there. Names starting with % belong to the system, and are replaced.
(define (program-to-load path)
  (let* ((program (expand-file path #f))
         (ours (filter (lambda (n) (and (symbol-bound? n) (not (string-prefix? "%" (symbol->string n)))))
                       (defined-names program))))
    (rename-globals program (cons 'command-line ours) "run:")))

(define (run-program path arguments)
  (set-symbol-value! 'run:command-line (lambda () arguments))
  (let ((program (compile path (lambda (path) (compile-definitions (program-to-load path))) report)))
    (load-native program)               ; error-frames knows that the program's stack starts here
    (exit 0)))
