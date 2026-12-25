;; What run.sh adds to a copy of the library: variables whose first value is a constant, see docs/RUNTIME.md.
(define %test-table '#(10 20 (30)))
(define %test-sum (+ (vector-ref %test-table 0) (vector-ref %test-table 1)))     ; computed from one when the program starts
(define %test-alias %test-table)
(define (test-user i) (vector-ref %test-table i))
(define (test-table) %test-table)
(define %test-assigned-later '(1 2))
(define (test-assign! x) (set! %test-assigned-later x))
(define (test-assigned) %test-assigned-later)
(define %test-unused '(nobody uses this one))
