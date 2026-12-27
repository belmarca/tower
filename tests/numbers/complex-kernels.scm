;; Two programs with complex numbers, each once more with two real numbers in place of each complex one: a Fourier transform and the
;; values of a polynomial. Both ways must give the same numbers, to the last bit. Prints how long each took, for docs/COMPLEX.md;
;; its argument says how often to repeat (1: a test).
(import (scheme base) (scheme complex) (scheme inexact) (scheme write) (scheme time) (scheme process-context))

(define pi 3.141592653589793)

;; ---- The transform, in place: n is a power of 2

(define (swap! v i j) (let ((x (vector-ref v i))) (vector-set! v i (vector-ref v j)) (vector-set! v j x)))
(define (for-each-mirrored f n)          ; (f i j) for the pairs i < j with the bits of j those of i, turned around
  (let loop ((i 0) (j 0))
    (when (< i n)
      (if (< i j) (f i j))
      (let next ((m (quotient n 2)) (j j))
        (if (and (>= m 1) (>= j m)) (next (quotient m 2) (- j m)) (loop (+ i 1) (+ j m)))))))

(define (fft! v)
  (define n (vector-length v))
  (for-each-mirrored (lambda (i j) (swap! v i j)) n)
  (do ((half 1 (* 2 half))) ((>= half n))
    (let ((turn (make-polar 1. (/ (- pi) half))))
      (do ((k 0 (+ k (* 2 half)))) ((>= k n))
        (let loop ((i k) (w 1.+0.i))
          (when (< i (+ k half))
            (let ((a (vector-ref v i)) (b (* w (vector-ref v (+ i half)))))
              (vector-set! v i (+ a b))
              (vector-set! v (+ i half) (- a b))
              (loop (+ i 1) (* w turn)))))))))

(define (fft-parts! re im)
  (define n (vector-length re))
  (for-each-mirrored (lambda (i j) (swap! re i j) (swap! im i j)) n)
  (do ((half 1 (* 2 half))) ((>= half n))
    (let ((turn-re (* 1. (cos (/ (- pi) half)))) (turn-im (* 1. (sin (/ (- pi) half)))))
      (do ((k 0 (+ k (* 2 half)))) ((>= k n))
        (let loop ((i k) (wr 1.) (wi 0.))
          (when (< i (+ k half))
            (let* ((j (+ i half)) (ar (vector-ref re i)) (ai (vector-ref im i)) (r (vector-ref re j)) (s (vector-ref im j))
                   (br (- (* wr r) (* wi s))) (bi (+ (* wr s) (* wi r))))
              (vector-set! re i (+ ar br)) (vector-set! im i (+ ai bi))
              (vector-set! re j (- ar br)) (vector-set! im j (- ai bi))
              (loop (+ i 1) (- (* wr turn-re) (* wi turn-im)) (+ (* wr turn-im) (* wi turn-re))))))))))

;; ---- The polynomial: how many points of a square, times itself some times, does it send to a value of at most 1?

(define (polynomial coefficients z)
  (let loop ((l coefficients) (sum 0.+0.i))
    (if (null? l) sum (loop (cdr l) (+ (* sum z) (car l))))))
(define (small-values coefficients n)
  (let next ((i 0) (j 0) (count 0) (total 0.+0.i))
    (cond ((= i n) (values count total))
          ((= j n) (next (+ i 1) 0 count total))
          (else
           (let ((p (polynomial coefficients (make-rectangular (- (/ i 50.) 1.) (- (/ j 50.) 1.)))))
             (next i (+ j 1) (if (<= (magnitude p) 1.) (+ count 1) count) (+ total p)))))))

(define (size x y)                       ; as `magnitude'
  (let* ((x (abs x)) (y (abs y)) (large (if (< x y) y x)) (small (if (< x y) x y)))
    (if (= large 0.) 0. (let ((q (/ small large))) (* large (sqrt (+ 1. (* q q))))))))
(define (small-values-parts res ims n)
  (let next ((i 0) (j 0) (count 0) (total-re 0.) (total-im 0.))
    (cond ((= i n) (values count total-re total-im))
          ((= j n) (next (+ i 1) 0 count total-re total-im))
          (else
           (let ((x (- (/ i 50.) 1.)) (y (- (/ j 50.) 1.)))
             (let loop ((l res) (m ims) (re 0.) (im 0.))
               (if (null? l)
                   (next i (+ j 1) (if (<= (size re im) 1.) (+ count 1) count) (+ total-re re) (+ total-im im))
                   (loop (cdr l) (cdr m) (+ (- (* re x) (* im y)) (car l)) (+ (+ (* re y) (* im x)) (car m))))))))))

;; ---- Both ways

(define times (let ((l (cdr (command-line)))) (if (pair? l) (string->number (car l)) 1)))
(define (seconds what thunk)
  (let ((start (current-jiffy)))
    (do ((i 0 (+ i 1))) ((= i times)) (thunk))
    (when (> times 1)
      (display what) (display " ")
      (display (/ (round (* 1000. (/ (- (current-jiffy) start) (jiffies-per-second)))) 1000.)) (newline))))
(define (same what a b) (if (not (equal? a b)) (begin (display (list "FAILED:" what a b)) (newline) (exit 1))))

(define n 4096)
(define signal (let ((v (make-vector n))) (do ((i 0 (+ i 1))) ((= i n) v) (vector-set! v i (make-rectangular (sin (* i .01)) (/ i 5000.))))))
(let ((v signal) (re (vector-map real-part signal)) (im (vector-map imag-part signal)) (out #f) (out-re #f) (out-im #f))
  (seconds "fft-complex" (lambda () (set! out (vector-copy v)) (fft! out)))
  (seconds "fft-parts" (lambda () (set! out-re (vector-copy re)) (set! out-im (vector-copy im)) (fft-parts! out-re out-im)))
  (same "fft" (vector-map real-part out) out-re)
  (same "fft" (vector-map imag-part out) out-im))

(define coefficients '(0.5+0.25i -1.0+0.5i 0.125-2.0i 1.5+0.0i -0.75-0.3i 0.2+0.9i 1.0-1.0i 0.3+0.1i))
(let ((res (map real-part coefficients)) (ims (map imag-part coefficients)) (a #f) (b #f))
  (seconds "polynomial-complex" (lambda () (let-values (((count total) (small-values coefficients 100))) (set! a (list count (real-part total) (imag-part total))))))
  (seconds "polynomial-parts" (lambda () (let-values (((count re im) (small-values-parts res ims 100))) (set! b (list count re im)))))
  (same "polynomial" a b))
(if (= times 1) (begin (display "complex kernels: the same both ways") (newline)))
