;; The example of docs/REPLAY.md: a race, and what the report about it must say.
(check-schedules
  (lambda ()
    (let* ((count 0) (work (lambda () (set! count (+ count 1)))) (t (spawn work)))
      (work) (thread-join t) count))
  'expect (lambda (n) (= n 2)))
