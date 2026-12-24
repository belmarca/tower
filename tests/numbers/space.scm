(exact-numbers)
;; Loops with large numbers and ratios need no stack, also where arithmetic is the last thing that a procedure
;; does: it is no tail call, so that errors show where they are, but it returns. run.sh allows 60 MB, where
;; 3 million frames are too many.
(define big (expt 2 70))
(define (f n acc) (if (= n 0) acc (f (- n 1) (remainder (* acc 3) big))))
(define (g n acc) (if (= n 0) (+ acc big) (h (- n 1) (- acc big))))
(define (h n acc) (if (= n 0) (* acc big) (g (- n 1) (+ acc big))))
(define (j n acc) (cond ((= n 0) acc) ((odd? n) (j (- n 1) (+ acc 1/3))) (else (j (- n 1) (- acc 1/3)))))
(print (f 5000000 (+ big 1)) " " (g 5000000 big) " " (j 5000000 0))
