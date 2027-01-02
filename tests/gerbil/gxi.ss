;; The command `gxi' of Gerbil, for tests that start another one: start.scm runs this file, with the arguments after it.
(include "gxi-main.ss")
(apply gxi-main (cddr (command-line)))
