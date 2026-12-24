;; Running out of memory is an error like others: try catches it, in any thread, again and again.
(define (deep n) (+ 1 (deep (+ n 1))))
(define (long l) (long (cons (if (null? l) 1 (car l)) l)))
(define (kind thunk) (try thunk condition-kind))
(define (check what x) (print what ": " x))
(let loop ((i 0))
  (if (< i 4) (begin (check "recursion" (kind (lambda () (deep 0)))) (loop (+ i 1)))))
(check "list" (kind (lambda () (long '()))))
(check "vector" (kind (lambda () (make-vector 1000000000 0))))
;; Large objects that do not survive are no problem.
(let loop ((i 0) (sum 0))
  (if (< i 30) (loop (+ i 1) (+ sum (vector-length (make-vector 5000000 i)))) (check "garbage" sum)))
;; What others hold stays intact.
(define kept (iota 100000))
(define t (spawn (lambda () (kind (lambda () (deep 0))))))
(check "thread" (thread-join t))
(check "kept" (apply + kept))
(deep 0)
