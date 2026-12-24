;; Naive Fibonacci: procedure calls and fixnum arithmetic, nothing else.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (fib n)
  (if (< n 2)
      n
      (+ (fib (- n 1)) (fib (- n 2)))))

(display (fib (size-argument 42)))
(newline)
