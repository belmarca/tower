;; bin/tower run examples/blas/main.scm
(import (scheme base) (scheme write) (scheme time) (srfi 160 f64) (blas))

(define (show . l) (for-each display l) (newline))
(show (dot (f64vector 1. 2. 3.) (f64vector 4. 5. 6.)))                      ; 32.0
(show (matrix* 2 3 2 (f64vector 1. 2. 3. 4. 5. 6.) (f64vector 1. 0. 0. 1. 1. 1.)))
(show (solve (f64vector 2. 1. 1. 3.) (f64vector 3. 5.)))                    ; 2x + y = 3, x + 3y = 5
(show (guard (e (#t (error-object-message e))) (solve (f64vector 1. 2. 2. 4.) (f64vector 1. 1.))))
(show (guard (e (#t (error-object-message e))) (dot (f64vector 1.) (f64vector 1. 2.))))

(define (time-of name f) (let ((s (current-jiffy))) (f) (show name ": " (exact (round (/ (- (current-jiffy) s) 1000))) " us")))
(define n 500)
(define a (f64vector-map (lambda (x) x) (make-f64vector (* n n) 1.0)))
(do ((i 0 (+ i 1))) ((= i (* n n))) (f64vector-set! a i (inexact (+ (modulo (* i 7919) 1009) (if (= 0 (modulo i (+ n 1))) 30000 0)))))
(define b (matrix* n n 1 a (make-f64vector n 1.0)))
(define x #f)
(time-of "product 500 x 500" (lambda () (matrix* n n n a a)))
(time-of "solve 500 equations" (lambda () (set! x (solve a b))))
(show "largest error: " (f64vector-fold (lambda (m e) (max m (abs (- e 1.0)))) 0.0 x))
