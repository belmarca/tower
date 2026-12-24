;; Not enough memory: an error, which comes at the same time in a replay, though that may
;; collect at other times. See run.sh, which sets TOWER_MEMORY.
(define (endless n) (+ 1 (endless (+ n 1))))
(define (grow n) (make-vector n 0) (grow (* n 2)))
(define (kind-of thunk) (try thunk condition-kind))

(print "recursion: " (kind-of (lambda () (endless 0))))
(define t (spawn (lambda () (kind-of (lambda () (endless 0))))))
(sleep 0.01)
(print "in a thread: " (thread-join t))
(print "one large object: " (kind-of (lambda () (grow 1000))))
(print "clock: " (%clock))
