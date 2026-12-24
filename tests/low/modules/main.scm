;;; main.scm -- low-level procedures from modules, called directly, by a macro, as values, and
;;; from low-level procedures here.

(use "middle.scm")
(use "bits.scm")
(use "exact.scm")

(define-primitive (twice (x value)) value (word->fixnum (* 200 (fixnum->word x))))
(define-primitive (set-second! (s value) (x value)) void (set-pair-of-words-second! s (popcount (fixnum->word x))))

(define two (make-string 16 0))
(set-second! two 255)
(print (list (bits-in "abc") (map bits-in '("a" "ab")) (with-bits "aa") (count-all '("" "a"))
             (second-bits two) (byte-ref two 8) (twice 1) (bits#bits-in "abc")))
(print (mix 1 2) " " (large 2) " " (map mix '(1 2) '(3 4)))
