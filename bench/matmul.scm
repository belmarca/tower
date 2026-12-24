;; Multiply two n by n matrices of flonums, stored row by row in flat vectors.
;; The second matrix is transposed first, so that the inner loop is a dot
;; product of two rows.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (make-matrix n f)
  (let ((m (make-vector (* n n) 0.0)))
    (do ((i 0 (+ i 1))) ((= i n) m)
      (do ((j 0 (+ j 1))) ((= j n))
        (vector-set! m (+ (* i n) j) (f i j))))))

(define (transpose m n)
  (make-matrix n (lambda (i j) (vector-ref m (+ (* j n) i)))))

(define (dot-product a a-start b b-start n)
  (let loop ((k 0) (sum 0.0))
    (if (= k n)
        sum
        (loop (+ k 1)
              (+ sum (* (vector-ref a (+ a-start k))
                        (vector-ref b (+ b-start k))))))))

(define (multiply a b n)
  (let ((bt (transpose b n)))
    (make-matrix n (lambda (i j) (dot-product a (* i n) bt (* j n) n)))))

(define (sum-elements m)
  (let ((n (vector-length m)))
    (let loop ((i 0) (sum 0.0))
      (if (= i n) sum (loop (+ i 1) (+ sum (vector-ref m i)))))))

(define (main n)
  (let* ((a (make-matrix n (lambda (i j) (/ 1.0 (fixnum->flonum (+ i j 1))))))
         (b (make-matrix n (lambda (i j) (fixnum->flonum (- i j)))))
         (c (multiply a b n)))
    (display (flonum->fixnum (* 1e6 (vector-ref c 1))))
    (newline)
    (display (flonum->fixnum (* 1e6 (sum-elements c))))
    (newline)))

(main (size-argument 700))
