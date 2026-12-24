;; Control-C stops a native loop, shows its variables, and lets it go on.
(host-declare (c "#include <signal.h>"))
(define-host (interrupt-me) int (c "raise(SIGINT)"))
(define (count-squares n)
  (let loop ((i 0) (squares 0) (x 0.5))
    (cond ((= i n) (list squares x))
          (else
           (if (= i 100) (interrupt-me))
           (loop (+ i 1) (if (= (* 7 (quotient i 7)) i) (+ squares 1) squares) (* x 1.001))))))
(print (count-squares 1000))
