; Big numbers of things: nothing may overflow the C stack, nor leak.
(include "../show.scm")
(define (list . l) l)
; tail calls in all tail positions
(define (loop1 n) (if (= n 0) 'done (loop1 (- n 1))))
(define (loop2 n) (begin 1 (if (= n 0) 'done (let ((m n)) (letrec ((k (- m 1))) (loop2 k))))))
(define (loop3 n) (define k (- n 1)) (if (= n 0) 'done (apply loop3 (cons k '()))))
(define (loop4 n) (if (= n 0) 'done (call/cc (lambda (k) (loop4 (- n 1))))))
(define (loop5 n . rest) (if (= n 0) 'done (loop5 (- n 1) n n n)))
(show (loop1 3000000) (loop2 1000000) (loop3 1000000) (loop4 1000000) (loop5 1000000))
; deep recursion
(define (count n) (if (= n 0) 0 (+ 1 (count (- n 1)))))
(show (count 1000000) (count 1000000))
(define (build n) (if (= n 0) '() (cons n (build (- n 1)))))
(define (len l n) (if (null? l) n (len (cdr l) (+ n 1))))
(show (len (build 1000000) 0))
; a big stack in a continuation
(define (dive n) (if (= n 0) (call/cc (lambda (k) k)) (let ((k (dive (- n 1)))) k)))
(define k (dive 100000))
(if (procedure? k) (k 'back))
; many arguments
(define (iota n l) (if (= n 0) l (iota (- n 1) (cons n l))))
(show (apply + (iota 100000 '())))
(show (vector-length (apply vector (iota 100000 '()))))
; deeply nested code, made by macros
(define (nest n) (if (= n 0) 0 (list '+ 1 (nest (- n 1)))))
(define-macro (nested n) (nest n))
(show (nested 100000))
(define (nest-lambda n) (if (= n 0) 'x (list (list 'lambda '() (nest-lambda (- n 1))))))
(define-macro (nested-lambda n) (list 'let '((x 5)) (nest-lambda n)))
(show (nested-lambda 300))
(define (nest-if n) (if (= n 0) ''end (list 'if (list '= 'x n) n (nest-if (- n 1)))))
(define-macro (nested-if n) (nest-if n))
(define (search x) (nested-if 20000))
(show (search 20000) (search 1) (search 0))
; live data survives many collections, garbage does not accumulate
(define keep (iota 200000 '()))
(define (churn n) (if (= n 0) 'ok (begin (make-vector 100 n) (churn (- n 1)))))
(show (churn 1000000))
(show (apply + keep))
(show (string-length (make-string 100000000 65)) (vector-length (make-vector 10000000 'a)))
; many symbols
(define name (make-string 4 97))
(define (symbols n)
  (if (= n 0) 'ok
      (begin (byte-set! name 0 (remainder n 256)) (byte-set! name 1 (remainder (quotient n 256) 256))
             (byte-set! name 2 (quotient n 65536)) (string->symbol name) (symbols (- n 1)))))
(show (symbols 100000))
