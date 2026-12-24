;; The compiler as a program.
;;
;;     tower program.scm -o program.c [--library dir/] [--ir] [--source]
;;     tower --repl [file.scm]
;;     tower --run program.scm argument ...

(include "../lib/all.scm")
(include "../lib/eval.scm")
(include "prims.scm")
(include "expand.scm")
(include "optimize.scm")
(include "lower.scm")
(include "improve.scm")
(include "ir-check.scm")
(include "live.scm")
(include "image.scm")
(include "backend-c.scm")
(include "compile.scm")
(include "repl.scm")
(include "driver.scm")
(include "run.scm")

(define (report c) (write-string (string-append "error: " (condition->string c) "\n") stderr))

(define (start-repl files)
  (set! source-file "typed")
  (for-each load-file files)
  (repl))

(main compile-file report start-repl run-program (command-line))
