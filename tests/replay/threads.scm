;; Everything that a run gets from outside: slow input, the clock, sleeping threads, timeouts;
;; and threads whose order depends on time slices.
(print "ready")
(flush-output)
(define lines (new-channel 2))
(define log (new-channel 1000))
(define counter 0)

(spawn (lambda ()
         (let loop ()
           (let ((l (read-line)))
             (if (eof-object? l) (channel-close! lines) (begin (channel-send! lines l) (loop)))))))

(define (work n) (let loop ((i 0) (s 0)) (if (= i n) s (loop (+ i 1) (bitwise-xor s (* i 7))))))
;; A race: another thread may run between reading the counter and writing it.
(define workers
  (map (lambda (k)
         (spawn (lambda ()
                  (let loop ((i 0))
                    (when (< i 200)
                      (let ((c counter)) (work 500) (set! counter (+ c 1)))
                      (if (= 0 (remainder i 50)) (begin (channel-send! log (list k i counter)) (sleep 0.002)))
                      (loop (+ i 1)))))))
       (iota 5)))

(let loop ((timeouts 0))
  (select
    ((receive l lines)
     (if (eof-object? l) (print "timeouts: " timeouts)
         (begin (print "line " l " at " (remainder (%clock) 1000000)) (loop timeouts))))
    ((timeout 0.01) (loop (+ timeouts 1)))))
(for-each thread-join workers)
(channel-close! log)
(channel-for-each print log)
(print "counter: " counter " clock: " (%clock))
