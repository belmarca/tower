;; Section 4.1: primitive expression types
(import (scheme base) (check))

;; 4.1.1 Variable references
(define x 28)
(check x => 28)

;; 4.1.2 Literal expressions
(check (quote a) => (string->symbol "a"))
(check (quote #(a b c)) => (vector 'a 'b 'c))
(check (quote (+ 1 2)) => (list '+ 1 2))
(check 'a => (quote a))
(check '() => (list))
(check ''a => (list 'quote 'a))
(check '"abc" => "abc")
(check "abc" => (string #\a #\b #\c))
(check '145932 => 145932)
(check 145932 => (+ 145931 1))
(check '#t => #t)
(check #(1 2) => (vector 1 2))
(check #u8(1 2) => (bytevector 1 2))
(define (constant) '(1 "two" #(3)))
(check (eq? (constant) (constant)) => #t)

;; 4.1.3 Procedure calls
(check (+ 3 4) => 7)
(check ((if #f + *) 3 4) => 12)
(check-error (5 5))
(check-error ((lambda (x) x)))
(check-error ((lambda (x) x) 1 2))

;; 4.1.4 Procedures
(check (procedure? (lambda (x) (+ x x))) => #t)
(check ((lambda (x) (+ x x)) 4) => 8)
(define reverse-subtract (lambda (x y) (- y x)))
(check (reverse-subtract 7 10) => 3)
(define add4 (let ((x 4)) (lambda (y) (+ x y))))
(check (add4 6) => 10)
(check ((lambda x x) 3 4 5 6) => '(3 4 5 6))
(check ((lambda (x y . z) z) 3 4 5 6) => '(5 6))
(check ((lambda (x y . z) z) 3 4) => '())

;; 4.1.5 Conditionals
(check (if (> 3 2) 'yes 'no) => 'yes)
(check (if (> 2 3) 'yes 'no) => 'no)
(check (if (> 3 2) (- 3 2) (+ 3 2)) => 1)
(check (if '() 'true 'false) => 'true)
(check (if 0 'true 'false) => 'true)

;; 4.1.6 Assignments
(define y 2)
(check (+ y 1) => 3)
(set! y 4)
(check (+ y 1) => 5)
(check (let ((n 0)) (let ((add! (lambda () (set! n (+ n 1)) n))) (add!) (add!))) => 2)

;; 4.1.7 Inclusion
(include "included.scm")
(check included-variable => 'Included)
(check (let () (include "included.scm") (included-procedure 1)) => '(Included 1))
(include-ci "included.scm")
(check included-variable => 'included)
(check (+ 1 (include "included-expression.scm")) => 43)
(include "included/outer.scm")
(check from-inner => 1)

;; More arguments than the 255 that a call has room for: 1 2 ... 8, 64 times
(define-syntax with-512 (syntax-rules () ((_ f) (four-times f (a b c) (1 2 3 4 5 6 7 8)))))
(define-syntax four-times
  (syntax-rules ()
    ((_ f () (x ...)) (f x ...))
    ((_ f (step . steps) (x ...)) (four-times f steps (x ... x ... x ... x ...)))))
(define (sum . l) (apply + l))
(define procedures (vector sum list (lambda (a b . rest) (length rest))))
(check (with-512 sum) => 2304)
(check (with-512 (vector-ref procedures 0)) => 2304)
(check (length (with-512 (vector-ref procedures 1))) => 512)
(check (with-512 (vector-ref procedures 2)) => 510)
(check (with-512 +) => 2304)

(finish)
