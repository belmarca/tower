;; Complex numbers for complex.py: each line of input is an operation and its operands, in the syntax of Scheme.
(import (scheme base) (scheme complex) (scheme inexact) (scheme write))

(define (words line)
  (let loop ((l (reverse (string->list line))) (word '()) (words '()))
    (cond ((null? l) (cons (list->string word) words))
          ((char=? (car l) #\space) (loop (cdr l) '() (cons (list->string word) words)))
          (else (loop (cdr l) (cons (car l) word) words)))))
(define (number s) (or (string->number s) (error "not a number:" s)))

;; Loops whose variables the compiler takes for flonums if it can: the values must be right all the same.
(define (power-sum z n) (let loop ((i 0) (p 1.0) (s 0.0)) (if (= i n) s (loop (+ i 1) (* p z) (+ s (* p z))))))
(define (mixed z n) (let loop ((i 0) (s 0.5)) (if (= i n) s (loop (+ i 1) (if (odd? i) (+ s z) (* s 2.0))))))

(define operations
  `((+ ,(lambda (a b) (+ a b))) (- ,(lambda (a b) (- a b))) (* ,(lambda (a b) (* a b))) (/ ,(lambda (a b) (/ a b)))
    (negate ,(lambda (a) (- a))) (square ,square) (expt ,expt)
    (sqrt ,(lambda (a) (sqrt a))) (exp ,exp) (log ,log) (sin ,sin) (cos ,cos) (tan ,tan) (asin ,asin) (acos ,acos)
    (atan ,atan) (magnitude ,magnitude) (angle ,angle)
    (polar ,(lambda (a) (make-polar (magnitude a) (angle a))))
    (root-and-add ,(lambda (a b) (+ (sqrt a) 1.0 (* 2.0 (sqrt b))))) ; both may be negative flonums
    (power-sum ,(lambda (z) (power-sum z 5))) (mixed ,(lambda (z) (mixed z 6)))
    (radix ,(lambda (a) (if (eqv? a (string->number (number->string a 2) 2)) a 'different)))
    (text ,(lambda (a) (if (eqv? a (string->number (number->string a))) a 'different)))))

(let loop ()
  (let ((line (read-line)))
    (if (not (eof-object? line))
        (let ((l (words line)))
          (display (apply (cadr (assq (string->symbol (car l)) operations)) (map number (cdr l))))
          (newline)
          (loop)))))
