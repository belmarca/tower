;;; bits.scm -- a module with low-level procedures: its own names, exported ones, a layout, a macro.

(export popcount bits-in pair-of-words-second set-pair-of-words-second! with-bits count-all)

(define-layout (pair-of-words value 2) (header word) (first word) (second word))

(define-primitive (popcount (x word)) word
  (let loop ((x x) (n 0))
    (if (= x 0) n (loop (bitwise-and x (- x 1)) (+ n 1)))))

(define-primitive (twice (x word)) word (* 2 x))         ; main.scm has another one

(define-primitive (bits-in (s value)) value
  (let ((sum 0) (p (string-object-bytes s)))
    (for (i 0 (string-object-length s)) (set! sum (+ sum (popcount (load-byte (+ p i))))))
    (word->fixnum (quotient (twice sum) 2))))

(define-macro (with-bits x) `(,(own-name bits-in) ,x))

(define (count-all l) (map bits-in l))   ; as a procedure
