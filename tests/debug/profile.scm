;; The profiler: slow does three quarters of the work, quick the rest; deep recursion.
(define (repeat f n) (if (= n 0) 0 (+ (f) (repeat f (- n 1)))))
(define (slow) (let loop ((i 0) (s 0)) (if (= i 300000) s (loop (+ i 1) (bitwise-xor s (remainder i 7))))))
(define (quick) (let loop ((i 0) (s 0)) (if (= i 100000) s (loop (+ i 1) (bitwise-xor s (remainder i 7))))))
(define results (list (repeat slow 300) (repeat quick 300)))
(print (car results))
