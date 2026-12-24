;; Sieve of Eratosthenes over a byte string: count the primes below n.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (cross-out! flags n p)
  (let loop ((i (* p p)))
    (when (< i n)
      (byte-set! flags i 0)
      (loop (+ i p)))))

(define (count-primes n)
  (let ((flags (make-string n 1)))
    (let loop ((p 2))
      (when (< (* p p) n)
        (when (= (byte-ref flags p) 1)
          (cross-out! flags n p))
        (loop (+ p 1))))
    (let loop ((i 2) (count 0))
      (if (< i n)
          (loop (+ i 1) (+ count (byte-ref flags i)))
          count))))

(display (count-primes (size-argument 50000000)))
(newline)
