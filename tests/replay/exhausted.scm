;; Goes on needing more memory after each error, until there is no room for another one.
(define errors 0)
(define kept '())
(define (grow) (set! kept (cons (make-vector 100 0) kept)) (grow))
(define (again)
  (try grow (lambda (c) (set! errors (+ errors 1)) (print "error " errors ": " (condition-kind c)) (flush-output)))
  (again))
(again)
