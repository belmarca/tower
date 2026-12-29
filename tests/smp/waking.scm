;; Is a processor woken when there is a thread for it? A thread that was overlooked stays in the queue of the processor that made it ready,
;; which runs it itself when it waits, or 5 ms later when its time slice is over. So a wake-up that is lost only costs time, and no result shows it.
;; Here whoever makes a thread ready keeps its processor (%hold!: no interruptions, no end of the time slice) until the other one has run. If nobody comes,
;; that is for ever: in the runtime with -DNO_SECOND_LOOK, where the ticker does not help. (With the ticker it is a millisecond.)
(include "common.scm")
(define cores (%core-count))
(define (held-until c n) (%hold!) (spin-until c n) (%let-go!))

;; One thread at a time, after a pause of 0 to some 30 microseconds: so the others are searching, or just going to sleep, or asleep.
(define (one-by-one n)
  (let ((ran (make-cell 0)) (go (new-channel)) (random (new-random 1)))
    (let ((t (spawn (lambda () (times n (lambda (i) (channel-receive! go) (add! ran 1)))))))
      (times n (lambda (i)
        (work (random (if (= 0 (remainder i 2)) 300 8000)))
        (%hold!) (channel-send! go i) (spin-until ran (+ i 1)) (%let-go!)))
      (thread-join t)
      (add! ran 0))))

;; Two at once, that meet: each keeps its processor until the other one is there. The second is ready while somebody searches already, and so
;; nobody is woken for it, but who finds the first has to wake another one.
(define (two-that-meet n)
  (let ((met (make-cell 0)) (random (new-random 2)))
    (times n (lambda (i)
      (let ((meet (lambda () (%hold!) (add! met 1) (let loop () (if (< (add! met 0) (* 2 (+ i 1))) (loop))) (%let-go!))))
        (work (random 3000))
        (%hold!)
        (let ((a (spawn meet)) (b (spawn meet)))
          (let loop () (if (< (add! met 0) (* 2 (+ i 1))) (loop)))
          (%let-go!)
          (thread-join a) (thread-join b)))))
    (add! met 0)))

(if (>= cores 2) (check "one thread at a time" (one-by-one (* 300 scale)) (* 300 scale)))
(if (>= cores 3) (check "two that meet" (two-that-meet (* 200 scale)) (* 400 scale)))
(finish-checks "waking")
