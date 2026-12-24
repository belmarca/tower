;; What do green threads cost, and what do several cores bring?
;;
;;     TOWER_CORES=1 threads

(define (times n f) (let loop ((i 0)) (if (< i n) (begin (f i) (loop (+ i 1))))))
(define (report name n thunk)
  (let ((start (%clock)))
    (thunk)
    (let ((ns (- (%clock) start)))
      (print name ": " (quotient ns n) " ns each, " (quotient ns 1000000) " ms in all"))))

(define n 1000000)
(report "spawn and join, one at a time" n
        (lambda () (times n (lambda (i) (thread-join (spawn (lambda () i)))))))
(report "100000 threads alive at once" 100000
        (lambda ()
          (let* ((c (new-channel)) (l (map (lambda (i) (spawn (lambda () (channel-receive! c)))) (iota 100000))))
            (times 100000 (lambda (i) (channel-send! c i)))
            (for-each thread-join l))))
(report "yield, between two threads" (* 2 n)
        (lambda ()
          (let ((t (spawn (lambda () (times n (lambda (i) (thread-yield)))))))
            (times n (lambda (i) (thread-yield)))
            (thread-join t))))
(report "message through a channel, there and back" n
        (lambda ()
          (let ((there (new-channel)) (back (new-channel)))
            (spawn (lambda () (times n (lambda (i) (channel-send! back (channel-receive! there))))))
            (times n (lambda (i) (channel-send! there i) (channel-receive! back))))))
(report "message through a channel with room for 1000" n
        (lambda ()
          (let ((c (new-channel 1000)))
            (spawn (lambda () (times n (lambda (i) (channel-send! c i)))))
            (times n (lambda (i) (channel-receive! c))))))
(define m (new-mutex))
(report "mutex, lock and unlock" (* 10 n)
        (lambda () (times (* 10 n) (lambda (i) (mutex-lock! m) (mutex-unlock! m)))))

(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
(report "fib 32 by 64 threads (computing)" 64
        (lambda () (parallel-map (lambda (i) (fib 32)) (iota 64))))
(define (tree d) (if (= d 0) '() (cons (tree (- d 1)) (tree (- d 1)))))
(define (size t) (if (null? t) 1 (+ (size (car t)) (size (cdr t)))))
(report "trees of 2^16 by 640 threads (allocating)" 640
        (lambda () (parallel-map (lambda (i) (size (tree 16))) (iota 640))))
