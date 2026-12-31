;; r = a x + b y for whole vectors, and the dot product of r and x; again and again.
(import (scheme base) (scheme write) (srfi 160 f64))

(define (combine! r a x b y)
  (do ((i 0 (+ i 1))) ((= i (f64vector-length r)))
    (f64vector-set! r i (+ (* a (f64vector-ref x i)) (* b (f64vector-ref y i))))))

(define (dot x y)
  (do ((i 0 (+ i 1))
       (sum 0.0 (+ sum (* (f64vector-ref x i) (f64vector-ref y i)))))
      ((= i (f64vector-length x)) sum)))

(define (ramp n step)
  (let ((v (make-f64vector n)))
    (do ((i 0 (+ i 1))) ((= i n) v)
      (f64vector-set! v i (* step (inexact i))))))

(define (main n rounds)
  (let ((x (ramp n 0.001)) (y (ramp n -0.0005)) (r (make-f64vector n)))
    (do ((k 0 (+ k 1))
         (a 0.5 (begin (combine! r a x 0.25 y) (/ (dot r x) (dot x x)))))
        ((= k rounds) (display (round (* 1e9 a))) (newline)))))

(main 1000 60000)
