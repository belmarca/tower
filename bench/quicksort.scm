;; Sort a vector of n pseudo random fixnums with a hand-written quicksort.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

;; The "minimal standard" generator of Park and Miller.
(define (next-random x) (remainder (* x 16807) 2147483647))

(define (random-vector n)
  (let ((v (make-vector n 0)))
    (let loop ((i 0) (x 42))
      (if (= i n)
          v
          (begin
            (vector-set! v i x)
            (loop (+ i 1) (next-random x)))))))

(define (scan-up v i pivot)
  (if (< (vector-ref v i) pivot) (scan-up v (+ i 1) pivot) i))

(define (scan-down v j pivot)
  (if (> (vector-ref v j) pivot) (scan-down v (- j 1) pivot) j))

;; Sort elements low..high of v.
(define (quicksort! v low high)
  (when (< low high)
    (let ((pivot (vector-ref v (quotient (+ low high) 2))))
      (let partition ((i low) (j high))
        (let ((i (scan-up v i pivot)) (j (scan-down v j pivot)))
          (if (< i j)
              (let ((x (vector-ref v i)))
                (vector-set! v i (vector-ref v j))
                (vector-set! v j x)
                (partition (+ i 1) (- j 1)))
              (let ((middle (if (= i j) (- j 1) j)))
                (quicksort! v low middle)
                (quicksort! v (if (= i j) (+ i 1) i) high))))))))

(define (sorted? v)
  (let ((n (vector-length v)))
    (let loop ((i 1))
      (or (>= i n)
          (and (<= (vector-ref v (- i 1)) (vector-ref v i))
               (loop (+ i 1)))))))

;; Depends on the order of the elements.
(define (checksum v)
  (let ((n (vector-length v)))
    (let loop ((i 0) (sum 0))
      (if (= i n)
          sum
          (loop (+ i 1) (remainder (+ (* sum 31) (vector-ref v i)) 1000000007))))))

(define (main n)
  (let ((v (random-vector n)))
    (quicksort! v 0 (- n 1))
    (display (if (sorted? v) "sorted" "NOT SORTED")) (newline)
    (display (checksum v)) (newline)))

(main (size-argument 5000000))
