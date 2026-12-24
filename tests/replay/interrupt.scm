;; What one thread does to another while it runs, waits, or hands something over; waiting for input
;; that does not come; and a module. Everything that depends on time is printed.
(use "shared.scm")
(set! %report-thread-error (lambda (t c) #f))
(define (end-of t) (try (lambda () (thread-join t)) (lambda (c) c)))

;; In a loop that never waits: soon, and at the same step each time.
(print "noticed after "
       (let* ((n 0) (t (spawn (lambda () (spin-until (lambda () (set! n (+ n 1)) #f))))))
         (sleep 0.01)
         (thread-raise! t 'enough)
         (list (end-of t) n)))

;; While it waits, or gives a value to somebody else
(define outcomes
  (map (lambda (i)
         (let* ((c (new-channel 1)) (m (new-mutex))
                (r (spawn (lambda () (channel-receive! c))))
                (s (spawn (lambda () (with-mutex m (channel-send! c 1))))))
           (if (even? i) (thread-yield))
           (if (= 0 (remainder i 3)) (sleep 0.0001))
           (thread-raise! s 'enough)
           (thread-raise! s 'enough)
           (let ((x (end-of s)))
             (channel-send! c 2)
             (list (eq? x 'enough) (end-of r) (mutex-state m)))))
       (iota rounds)))
(print "receivers got: " (delete-duplicates (map cadr outcomes)) ", mutexes free: " (not (any caddr outcomes)))
(print "ended by the error: " (length (filter car outcomes)))

(print "input: " (wait-for-input 0 0.02))
(print "clock: " (%clock))
