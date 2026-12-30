;;; Inside a callback, what stays inside it works: guard with a dynamic-wind between, also after a capture and far down. What a capture has
;;; moved must not be taken for something outside. An error that nothing inside handles goes to JavaScript.
(import (scheme base) (scheme write) (tower host))
(define-host (call (f (function () int))) void (js "try { console.log('returned ' + f()); } catch (e) { console.log('caught ' + e.message); }") calls-back)
(define (t name thunk) (display name) (display ": ") (flush-output-port) (write (guard (e (#t (if (error-object? e) (error-object-message e) e))) (thunk))) (newline) (flush-output-port))
(define (wind thunk) (dynamic-wind (lambda () #f) thunk (lambda () #f)))
(define keep '())
(t "guard outside" (lambda () (call (lambda () (raise 1))) 'went-on))
(t "guard outside, wind inside" (lambda () (call (lambda () (wind (lambda () (raise 2))))) 'went-on))
(t "guard outside, after a capture" (lambda () (call (lambda () (call/cc (lambda (c) (set! keep (cons c keep)))) (raise 3))) 'went-on))
(t "inner guard after a capture" (lambda () (call (lambda () (call/cc (lambda (c) (set! keep (cons c keep)))) (guard (e (#t 9)) (raise 3)))) 'done))
(t "deep recursion in callback" (lambda () (call (lambda () (let loop ((n 20000)) (if (= n 0) (guard (e (#t 10)) (wind (lambda () (raise 0)))) (+ 0 (loop (- n 1))))))) 'done))
(t "nested callbacks, exit from inner to outer" (lambda () (call (lambda () (guard (e (#t 11)) (call (lambda () (raise 5))) 12))) 'done))
(t "after all" (lambda () 'fine))
