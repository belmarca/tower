;; Arithmetic is compiled in line for fixnums and flonums, alone or nested. Called
;; through a variable, it is a procedure. Here every expression is evaluated both ways, for
;; all combinations of these numbers, and must give the same.
(import (scheme base) (scheme inexact) (scheme write) (check))

(define big 1152921504606846975)         ; the largest fixnum
(define numbers
  (list 0 1 -1 2 7 536870911 536870912 -536870912 -536870913 9007199254740992 9007199254740993 big (- big) (- (- big) 1)
        (+ big 1) 100000000000000000000 -100000000000000000000 1/3 -7/2
        0. -0. 1. -1. .1 2.5 1e300 -1e300 1e-300 5e-324 9007199254740992. 1152921504606846976. +inf.0 -inf.0 +nan.0
        'not-a-number))

(define (same? a b)
  (or (eqv? a b) (and (number? a) (number? b) (nan? a) (nan? b))))
(define (value f arguments) (guard (e (#t 'error)) (apply f arguments)))

;; ((arguments value-of-f value-of-g) ...) where these differ
(define (differences f g names)
  (let ((found '()))
    (define (compare arguments)
      (let ((a (value f arguments)) (b (value g arguments)))
        (if (not (same? a b)) (set! found (cons (list arguments a b) found)))))
    (for-each (lambda (a)
                (if (null? (cdr names))
                    (compare (list a))
                    (for-each (lambda (b) (compare (list a b))) numbers)))
              numbers)
    found))

(define procedures (list + - * / = < > <= >= sqrt inexact quotient remainder))

;; The names of the procedures come from where the macro is used: so they are
;; variables in the second copy of the expression.
(define-syntax compare
  (syntax-rules ()
    ((_ operations variables) #t)
    ((_ operations variables e rest ...)
     (begin
       (check (differences (lambda variables e) (apply (lambda operations (lambda variables e)) procedures) 'variables) => '())
       (compare operations variables rest ...)))))

(compare (+ - * / = < > <= >= sqrt inexact quotient remainder) (a)
  (- a) (+ a 1) (+ 1 a) (- a 1) (- 1 a) (- 0 a) (* a 2) (* 0 a) (* a -1) (/ a 2) (/ 1 a) (/ a 0)
  (= a 0) (< a 0) (> 9007199254740992 a) (= a 9007199254740993) (< a 9007199254740993) (= a 9007199254740992)
  (+ a .5) (- .5 a) (* 1.5 a) (* a .5) (/ a 0.) (< a .1)
  (sqrt a) (inexact a) (sqrt (* a a)) (+ (sqrt a) 1) (- (sqrt a)) (sqrt (- a))
  (quotient a 2) (remainder a 7) (quotient a -1) (quotient a 0) (remainder 100 a) (quotient a 2.) (inexact (+ a 1))
  (* a a) (+ (* a a a) (* 3 a) 1) (+ (* 2 3) a) (* a (/ 1 3)) (- (* a .5)))

(compare (+ - * / = < > <= >= sqrt inexact quotient remainder) (a b)
  (+ a b) (- a b) (* a b) (/ a b) (= a b) (< a b) (> a b) (<= a b) (>= a b)
  (+ (* a b) a) (- (* a a) (* b b)) (* (- a b) (+ a b)) (/ (+ a b) (- a b))
  (+ a b a) (- a b 1) (* 2 a b) (/ a 2 b) (* (+ 1 2) a b) (* a (/ 1 3) b)
  (< a b 3) (<= 0 a b) (= a b a) (> b a 1/2) (>= b 0. a) (< 1 a 2 b) (< 2 1 a) (<= 1 2 a b)
  (< (+ (* a a) (* b b)) 4.) (> (- a) b) (= (* a 2) (+ b 1)) (>= (sqrt a) (sqrt b))
  (+ (- a) (- b)) (- (- a (* b .5))) (+ (inexact a) b)
  (quotient a b) (remainder a b) (+ (* (quotient a b) b) (remainder a b)) (quotient (* a (+ a b)) 2)
  ;; variables of a loop that start as flonums stay in registers, whatever a and b are
  (let loop ((i 0) (sum 0.)) (if (= i 3) sum (loop (+ i 1) (+ sum (* a b)))))
  (let loop ((i 0) (sum 0.) (product 1.))
    (if (= i 3) (- sum product) (loop (+ i 1) (- a sum) (* b product)))))

;; Operands are evaluated once, also if they are not simple.
(check (let ((n 0)) (define (next) (set! n (+ n 1)) n) (list (* (next) (+ (next) (next) .5)) n)) => '(5.5 3))
(finish)
