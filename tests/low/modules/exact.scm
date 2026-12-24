;;; exact.scm -- in a file with exact numbers, low-level procedures still compute with words.

(exact-numbers)
(export mix large)

(define-primitive (mix (a value) (b value)) value
  (let ((s 0))
    (for (i 0 3) (set! s (+ (* s 3) (fixnum->word a) (fixnum->word b))))
    (word->fixnum (if (> s 10) (- s 1) s))))

(define (large n) (* 4611686018427387904 (mix n n)))
