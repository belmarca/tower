;; Spectral norm of the infinite matrix A(i,j) = 1/((i+j)(i+j+1)/2 + i + 1),
;; cut to n by n, by the power method (Computer Language Benchmarks Game).

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (element i j)
  (let ((d (+ i j)))
    (/ 1.0 (fixnum->flonum (+ (quotient (* d (+ d 1)) 2) i 1)))))

;; out := M v, where M(i,j) = (entry i j)
(define (multiply! entry n v out)
  (do ((i 0 (+ i 1))) ((= i n))
    (let loop ((j 0) (sum 0.0))
      (if (= j n)
          (vector-set! out i sum)
          (loop (+ j 1) (+ sum (* (entry i j) (vector-ref v j))))))))

;; out := (transpose A) A v
(define (multiply-AtA! n v out scratch)
  (multiply! element n v scratch)
  (multiply! (lambda (i j) (element j i)) n scratch out))

(define (dot-product a b)
  (let ((n (vector-length a)))
    (let loop ((i 0) (sum 0.0))
      (if (= i n)
          sum
          (loop (+ i 1) (+ sum (* (vector-ref a i) (vector-ref b i))))))))

(define (spectral-norm n)
  (let ((u (make-vector n 1.0))
        (v (make-vector n 0.0))
        (scratch (make-vector n 0.0)))
    (do ((i 0 (+ i 1))) ((= i 10))
      (multiply-AtA! n u v scratch)
      (multiply-AtA! n v u scratch))
    (flsqrt (/ (dot-product u v) (dot-product v v)))))

(display (flonum->fixnum (* 1e9 (spectral-norm (size-argument 2200)))))
(newline)
