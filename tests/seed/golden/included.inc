;; Included by macros.scm
(define included (quote (from a file)))
(define-macro (from-include x) x)
(show (from-include 1))
