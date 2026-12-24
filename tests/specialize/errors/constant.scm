;; Interpreters must not change their programs.
(define (run program) (set-car! program 1) (car program))
(print (specialized (run '(2 3))))
