;; Two threads that take two mutexes in opposite order.
(define a (new-mutex))
(define b (new-mutex))
(define (transfer from to amount)
  (with-mutex from
    (sleep 0.01)
    (with-mutex to (print "moved " amount))))
(define one (spawn (lambda () (transfer a b 10)) 'one))
(define two (spawn (lambda () (transfer b a 20)) 'two))
(thread-join one)
