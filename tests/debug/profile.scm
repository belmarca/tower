;; The profiler: slow does nine tenths of the work, quick the rest; deep recursion.
(define (repeat f n) (if (= n 0) 0 (+ (f) (repeat f (- n 1)))))
(define (slow) (let loop ((i 0) (s 0)) (if (= i 300000) s (loop (+ i 1) (bitwise-xor s (remainder i 7))))))
(define (quick) (let loop ((i 0) (s 0)) (if (= i 100000) s (loop (+ i 1) (bitwise-xor s (remainder i 7))))))
(define results (list (repeat slow 300) (repeat quick 100)))
(print (car results))
;; By line: this is four times as much work. The first call in both takes three quarters of it.
;; both is inlined, which changes neither the names nor the lines. How long it takes varies, or
;; it might keep step with the clock of the system, which would always see the same half.
(define (work n)
  (let loop ((i 0) (s 0))
    (if (= i n)
        s
        (loop (+ i 1) (bitwise-xor s (remainder i 7))))))
(define (both k)
  (+ (work (* 3 k))
     (work k)
     1))
(define (many n)
  (when (> n 0)
    (both (+ 50000 (remainder (* n 7919) 100000)))
    (many (- n 1))))
(many 1200)
