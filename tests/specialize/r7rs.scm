;; Nothing is specialized in R7RS programs, but the forms mean the same.
(import (scheme base) (scheme write) (tower specialize))

(define (power n x) (if (= n 0) 1 (* x (power (- n 1) x))))
(define cube (specialize power 3))
(write (list (cube 5) ((specialize power 3 2)) (specialized (power 4 3)) (as-known 1) (as-unknown 2) (as-named 'three 3)))
(newline)
