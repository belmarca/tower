;; Two threads lock two mutexes, each in another order.
(define a (new-mutex)) (define b (new-mutex))
(define (both x y) (mutex-lock! x) (sleep 0.01) (mutex-lock! y) (mutex-unlock! y) (mutex-unlock! x))
(define t (spawn (lambda () (both a b)) 'other))
(both b a)
