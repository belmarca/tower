;; tower run: names that the library or the compiler use too, arguments, records,
;; threads, eval, and an error at the end.
(define-macro (twice e) `(begin ,e ,e))
(define (filter x) (list 'mine x))              ; the library has one
(define definitions 'mine)                      ; the compiler has one
(define-record point x y)
(print (filter 1) " " definitions " " (command-line))
(print (make-point 1 2) " " (parallel-map (lambda (x) (* x x)) (iota 5)))
(twice (write-string "twice\n"))
(define (sum l) (if (null? l) 0 (+ (car l) (sum (cdr l)))))
(print (with-handler (lambda (c) 'caught) (lambda () (sum '(1 2)))))
(print (procedure-name sum) " " (procedure-parameters sum))
(sum '(1 2 x))
