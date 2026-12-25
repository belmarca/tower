;;; Hash tables in R7RS programs: what they do is in program.scm.
;;;
;;;     tower bench/tables/tables.scm -o tables && ./tables
;;;
;;; For the tables that Gambit has built in, there is gambit.scm.

(import (scheme base) (scheme write) (scheme time) (scheme process-context) (srfi 69))
(include "program.scm")
