;; stdin is slow; others go on, even with one core. If they did not, there would be about
;; one tick for each line. There is time for a hundred, but the machine may be busy.
(define done #f)
(define ticks 0)
(define ticker (spawn (lambda () (let loop () (if (not done) (begin (set! ticks (+ ticks 1)) (sleep 0.01) (loop)))))))
(let loop ((n 0))
  (let ((l (read-line stdin)))
    (if (eof-object? l) (print "lines: " n)
        (begin (print l) (loop (+ n 1))))))
(set! done #t)
(thread-join ticker)
(print "ticks: " (if (> ticks 8) "many" ticks))
