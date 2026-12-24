;; The compiler for R7RS programs, a program of its own (see docs/R7RS.md):
;;
;;     tower-r7rs program.scm -o program.c [--library dir/] [--ir]

(include "../lib/all.scm")
(include "../lib/eval.scm")
(include "../lib/r7rs/all.scm")
(include "prims.scm")
(include "expand.scm")
(include "host.scm")
(include "optimize.scm")
(include "lower.scm")
(include "improve.scm")
(include "live.scm")
(include "image.scm")
(include "backend-c.scm")
(include "host-c.scm")
(include "ir-check.scm")
(include "compile.scm")
(include "r7rs-names.scm")
(include "r7rs-syntax.scm")
(include "r7rs.scm")
(include "r7rs-compile.scm")
(include "driver.scm")

(set! %uncaught r7:uncaught)
(main compile-r7rs-file r7:report (lambda (files) (usage)) (lambda (path arguments) (usage)) (command-line)) ; no REPL yet
