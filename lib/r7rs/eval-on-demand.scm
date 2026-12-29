;;; eval-on-demand.scm -- what a program built with --eval-on-demand has in place of eval.scm: the same names, which fetch the second file and
;;; run it once, and call what it has then defined under these names (docs/SIDE-MODULES.md). %eval-file, its name, is made by the compiler.

(define (%eval-arrive) (%import-modules (list %eval-file)))
(define (r7:eval . arguments) (%eval-arrive) (apply r7:eval arguments))
(define (r7:load . arguments) (%eval-arrive) (apply r7:load arguments))
(define (r7:environment . arguments) (%eval-arrive) (apply r7:environment arguments))
(define (r7:interaction-environment . arguments) (%eval-arrive) (apply r7:interaction-environment arguments))
(define (r7:null-environment . arguments) (%eval-arrive) (apply r7:null-environment arguments))
(define (r7:scheme-report-environment . arguments) (%eval-arrive) (apply r7:scheme-report-environment arguments))
