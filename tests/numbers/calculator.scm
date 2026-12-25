(exact-numbers)
;; For compare.py: reads lines "operation argument ...", writes the results.

(include "../../lib/all.scm")

(define (number s) (or (string->number s) (error "not a number:" s)))
(define (show l) (display (car l)) (for-each (lambda (x) (write-string " ") (display x)) (cdr l)) (newline))
(define (bool x) (if x 1 0))

(define (integers a b)
  (append (list (+ a b) (- a b) (* a b) (* a a) (bool (< a b)) (bool (= a b)))
          (if (= b 0) '()
              (list (quotient a b) (remainder a b) (floor-quotient a b) (modulo a b) (gcd a b) (/ a b)))))
(define (bits a b)
  (list (bitwise-and a b) (bitwise-or a b) (bitwise-xor a b) (bitwise-not a) (integer-length a) (bit-count a)))
;; Nested, with more than two operands, and as the last thing a procedure does.
(define (nested a b)
  (list (- (* a a) (* b b)) (+ a b a 1) (- a) (- a b 1 b) (* a b a)
        (bool (<= a b)) (bool (>= a b)) (bool (and (< a b) (< b (+ b 1))))))
(define (ratios a b)
  (append (list (+ a b) (- a b) (* a b) (bool (< a b)) (bool (= a b)) (floor a) (ceiling a) (truncate a) (round a)
                (exact->inexact a) (numerator a) (denominator a))
          (if (= b 0) '() (list (/ a b)))))
(define (flonums x a)                   ; a flonum and an exact number
  (list (inexact->exact x) (bool (< x a)) (bool (= x a)) (bool (> x a)) (bool (= (exact->inexact (inexact->exact x)) x))))

(define (calculate op l)
  (define a (car l))
  (define b (if (pair? (cdr l)) (cadr l) #f))
  (case op
    ((integers) (integers a b))
    ((bits) (bits a b))
    ((nested) (nested a b))
    ((ratios) (ratios a b))
    ((flonums) (flonums a b))
    ((shift) (list (arithmetic-shift a b)))
    ((expt) (list (expt a b)))
    ((sqrt) (let ((s (exact-integer-sqrt a))) (list (car s) (cdr s))))
    ((gcd) (list (gcd a b)))
    ((expt-mod) (list (expt-mod a b (caddr l))))
    ((radix) (let ((s (number->string a b))) (list s (bool (= (string->number s b) a)))))
    (else (error "what is this?" op))))

(let loop ()
  (let ((line (read-line)))
    (if (not (eof-object? line))
        (let ((l (string-split line #\space)))
          (show (calculate (string->symbol (car l)) (map number (cdr l))))
          (loop)))))
