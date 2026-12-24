;; Fannkuch-redux (Computer Language Benchmarks Game): go through all
;; permutations of 0..n-1, reversing prefixes of each until 0 comes first.
;; Indexed access to tiny vectors of small integers.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

;; Reverse elements 0..last of v.
(define (reverse-prefix! v last)
  (let loop ((i 0) (j last))
    (when (< i j)
      (let ((x (vector-ref v i)))
        (vector-set! v i (vector-ref v j))
        (vector-set! v j x)
        (loop (+ i 1) (- j 1))))))

(define (count-flips! v)
  (let loop ((flips 0))
    (let ((first (vector-ref v 0)))
      (if (= first 0)
          flips
          (begin
            (reverse-prefix! v first)
            (loop (+ flips 1)))))))

(define (copy-elements! to from n)
  (do ((i 0 (+ i 1))) ((= i n))
    (vector-set! to i (vector-ref from i))))

;; Move the first element of v to position r, shifting the others left.
(define (rotate-prefix! v r)
  (let ((first (vector-ref v 0)))
    (do ((i 0 (+ i 1))) ((= i r) (vector-set! v r first))
      (vector-set! v i (vector-ref v (+ i 1))))))

;; Step `permutation` to the next one, in the order the benchmark prescribes.
;; count[r] is the number of rotations of the prefix 0..r still to do.
;; Returns #f after the last permutation.
(define (next-permutation! permutation count n)
  (let loop ((r 1))
    (if (= r n)
        #f
        (begin
          (rotate-prefix! permutation r)
          (vector-set! count r (- (vector-ref count r) 1))
          (if (> (vector-ref count r) 0)
              #t
              (begin
                (vector-set! count r (+ r 1))
                (loop (+ r 1))))))))

(define (main n)
  (let ((permutation (make-vector n 0))
        (work (make-vector n 0))
        (count (make-vector n 0)))
    (do ((i 0 (+ i 1))) ((= i n))
      (vector-set! permutation i i)
      (vector-set! count i (+ i 1)))
    (let loop ((even #t) (checksum 0) (most 0))
      (copy-elements! work permutation n)
      (let* ((flips (count-flips! work))
             (checksum (if even (+ checksum flips) (- checksum flips)))
             (most (if (> flips most) flips most)))
        (if (next-permutation! permutation count n)
            (loop (not even) checksum most)
            (begin
              (display checksum) (newline)
              (display most) (newline)))))))

(main (size-argument 10))
