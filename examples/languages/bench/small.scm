;; A functional program with closures: numbers, lists, higher-order procedures, assignment.
(include "../small.scm")

;;; interpreted
(define program (append '(
  (define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
  (define (iota i n) (if (= i n) '() (cons i (iota (+ i 1) n))))
  (define (map f l) (if (null? l) '() (cons (f (car l)) (map f (cdr l)))))
  (define (fold f x l) (if (null? l) x (fold f (f x (car l)) (cdr l))))
  (define (compose f g) (lambda (x) (f (g x))))
  (define (count-odd l) (let ((n 0)) (map (lambda (x) (if (= (remainder x 2) 1) (set! n (+ n 1)) 0)) l) n))
  (define (lists rounds sum)
    (if (= rounds 0) sum
        (let ((l (map (compose (lambda (x) (+ x rounds)) (lambda (x) (* x 3))) (iota 0 1000))))
          (lists (- rounds 1) (+ sum (+ (fold (lambda (a b) (+ a b)) 0 l) (count-odd l)))))))
  (print (fib 32))) '((print (lists 3000 0)))))
(run-small program)

;;; specialized
(small '(
  (define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
  (define (iota i n) (if (= i n) '() (cons i (iota (+ i 1) n))))
  (define (map f l) (if (null? l) '() (cons (f (car l)) (map f (cdr l)))))
  (define (fold f x l) (if (null? l) x (fold f (f x (car l)) (cdr l))))
  (define (compose f g) (lambda (x) (f (g x))))
  (define (count-odd l) (let ((n 0)) (map (lambda (x) (if (= (remainder x 2) 1) (set! n (+ n 1)) 0)) l) n))
  (define (lists rounds sum)
    (if (= rounds 0) sum
        (let ((l (map (compose (lambda (x) (+ x rounds)) (lambda (x) (* x 3))) (iota 0 1000))))
          (lists (- rounds 1) (+ sum (+ (fold (lambda (a b) (+ a b)) 0 l) (count-odd l)))))))
  (print (fib 32))
  (print (lists 3000 0))))

;;; by hand
(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
(define (iota2 i n) (if (= i n) '() (cons i (iota2 (+ i 1) n))))
(define (map2 f l) (if (null? l) '() (cons (f (car l)) (map2 f (cdr l)))))
(define (fold f x l) (if (null? l) x (fold f (f x (car l)) (cdr l))))
(define (compose f g) (lambda (x) (f (g x))))
(define (count-odd l) (let ((n 0)) (map2 (lambda (x) (if (= (remainder x 2) 1) (set! n (+ n 1)) 0)) l) n))
(define (lists rounds sum)
  (if (= rounds 0) sum
      (let ((l (map2 (compose (lambda (x) (+ x rounds)) (lambda (x) (* x 3))) (iota2 0 1000))))
        (lists (- rounds 1) (+ sum (+ (fold (lambda (a b) (+ a b)) 0 l) (count-odd l)))))))
(print (fib 32))
(print (lists 3000 0))
