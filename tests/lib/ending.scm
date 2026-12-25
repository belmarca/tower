;;; The ways in which a program can end; see run.sh.
(hide-program)                          ; so it is compiled as a whole, as it replaces a procedure of the library
(include "../../lib/all.scm")

(display "some output")
(case (string->symbol (car (command-line)))
  ((normally))
  ((exit) (exit 3))
  ((error) (error "it failed:" '(1 "two")))
  ((trap) (car 5))
  ((twice)                              ; an error while reporting an error
   (set! condition->string (lambda (c) (car c)))
   (error "it failed:"))
  ((hook)
   (set! %uncaught (lambda (c)
                     (write-string "my hook: " stderr)
                     (write-string (condition-message c) stderr)
                     (exit 9)))
   (error "it failed:" 1)))
