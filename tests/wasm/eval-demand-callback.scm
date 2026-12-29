;;; eval when it is first used, and first in a call from JavaScript (--eval-on-demand): where nothing can wait and the second file is not there,
;;; the call of eval raises an error that can be caught, and the next call outside one loads it. The argument chooses nothing: it is not read.
(import (scheme base) (scheme write) (scheme eval) (scheme repl) (tower host))

(define-host (call-it (f (function (int) int)) (n int)) int calls-back (js "f(n)"))
(define (show x) (write x) (newline))
(define (ev x) (eval x (interaction-environment)))
(define (try thunk) (guard (e (#t (if (error-object? e) (error-object-message e) e))) (thunk)))

(show (try (lambda () (call-it (lambda (n) (ev (list '* n n))) 3))))
(show (ev '(+ 1 2)))
(show (call-it (lambda (n) (ev (list '* n n))) 3))
