;; Ackermann's function (ack 3 n): calls in tail and non-tail position, and
;; recursion that gets 2^(n+3) frames deep.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (ack m n)
  (cond ((= m 0) (+ n 1))
        ((= n 0) (ack (- m 1) 1))
        (else (ack (- m 1) (ack m (- n 1))))))

(display (ack 3 (size-argument 12)))
(newline)
