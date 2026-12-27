;;; eval.scm -- what eval, load and environments need, front end included.
;;;
;;; Not part of all.scm: only programs that import (scheme eval), (scheme load) or
;;; (scheme repl) contain this, and with it the front end of the compiler. With `tower
;;; run' they use the one in the compiler instead: see src/r7rs-compile.scm.

(include "../../src/prims.scm")
(include "../../src/declare.scm")
(include "../../src/expand.scm")
(include "../../src/arithmetic.scm")
(include "../../src/r7rs-names.scm")
(include "../../src/r7rs-syntax.scm")
(include "../../src/scopes.scm")
(include "../../src/patterns.scm")
(include "../../src/r7rs.scm")
(include "../../src/phases.scm")
(include "environments.scm")

(set! instance "eval:")
