;; The compiler as a program.
;;
;;     tower program.scm -o program.c [--library dir/] [--ir] [--source]
;;     tower --repl [file.scm]
;;     tower --run program.scm argument ...
;;     tower --debug program.scm argument ...
;;     tower --profile program.scm argument ...

(include "../lib/all.scm")
(include "../lib/eval.scm")
(include "../lib/exact.scm")
(exact-library)                         ; programs that we run may use exact numbers
(hide-program)                          ; what follows
(include "prims.scm")
(include "expand.scm")
(include "host.scm")
(include "optimize.scm")
(include "lower.scm")
(include "improve.scm")
(include "ir-check.scm")
(include "live.scm")
(include "image.scm")
(include "backend-c.scm")
(include "host-c.scm")
(include "exact.scm")
(include "compile.scm")
(include "run.scm")
(include "repl.scm")
(include "profile.scm")
(include "driver.scm")

(define (report c) (write-string (string-append "error: " (condition->string c) "\n") stderr))

(define run (program-runner compile-program report 'run:command-line (lambda (path arguments) arguments)))

(main compile-file report repl
      (list (cons "--run" run) (cons "--debug" (debugger run)) (cons "--profile" (profiler run)))
      (command-line))
