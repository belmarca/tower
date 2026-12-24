;; The compiler as a program.
;;
;;     tower program.scm -o program.c [--library dir/] [--ir] [--source]

(include "../lib/all.scm")
(include "../lib/eval.scm")
(include "prims.scm")
(include "expand.scm")
(include "optimize.scm")
(include "lower.scm")
(include "improve.scm")
(include "live.scm")
(include "image.scm")
(include "backend-c.scm")
(include "compile.scm")
(include "driver.scm")

(main compile-file (command-line))
