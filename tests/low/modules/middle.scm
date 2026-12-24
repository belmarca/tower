;;; middle.scm -- uses the primitives of another module in one of its own.

(export second-bits)
(use "bits.scm")
(define-primitive (second-bits (s value)) value (word->fixnum (popcount (pair-of-words-second s))))
