(define loads 0)
(load "loaded.so")
(load "loaded.so")
(display (list loads (loaded-twice 21))) (newline)
;; A variable of the library that the program assigns: a module that may have the procedure in its code is refused.
(set! reverse! (lambda (l) l))
(with-exception-catcher (lambda (e) (display (error-exception-parameters e)) (newline)) (lambda () (load "assigned.so")))
