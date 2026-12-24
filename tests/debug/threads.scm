;; Breakpoints in threads that write to a string; errors in threads that are joined.
(define (triple x) (if (> x 9) (error "too large:" x) (* 3 x)))
(define (text x) (with-output-to-string (lambda () (display (+ 1 (triple x))))))
(define (texts l) (string-join (parallel-map text l) " "))
(print (texts '(1)) " " (texts '(2)) " " (texts '(3)))
(print (try (lambda () (texts '(10 11 12))) (lambda (c) (condition->string c))))
(print (texts '(20)))
