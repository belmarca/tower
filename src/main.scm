;; The compiler as a program.
;;
;;     tower program.scm -o program.c [--library dir/] [--ir] [--source]
;;     tower --repl [file.scm]
;;     tower --run program.scm argument ...
;;     tower --debug program.scm argument ...
;;     tower --profile program.scm argument ...
;;     tower --record log seed program.scm argument ...
;;     tower --replay log
;;     tower --debug-replay log

(include "../lib/all.scm")
(include "../lib/eval.scm")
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
(include "compile.scm")
(include "run.scm")
(include "repl.scm")
(include "profile.scm")
(include "replay.scm")
(include "driver.scm")

(define (report c) (write-string (string-append "error: " (condition->string c) "\n") stderr))

(define run (program-runner compile-program report 'run:command-line (lambda (path arguments) arguments)))

(main compile-file report repl
      (list (cons "--run" run) (cons "--debug" (debugger run)) (cons "--profile" (profiler run))
            (cons "--record" (recorder run)) (cons "--replay" (replayer run #f)) (cons "--debug-replay" (replayer run #t)))
      (command-line))
