;; A module, for interrupt.scm.
(export rounds spin-until)
(define rounds 300)
(define (spin-until done?) (let loop ((n 0)) (if (done?) n (loop (+ n 1)))))
