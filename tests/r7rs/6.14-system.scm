;; Section 6.14: system interface
(import (scheme base) (scheme process-context) (scheme time) (scheme file) (check))

;; File operations are tested in 6.13, load in 6.12.
(check (list? (command-line)) => #t)
(check (every-string? (command-line)) => #t)
(define (every-string? l) (or (null? l) (and (string? (car l)) (every-string? (cdr l)))))
(check (length (command-line)) => 2)
(check (get-environment-variable "TOWER_TEST") => "yes")
(check (get-environment-variable "NO_SUCH_VARIABLE") => #f)
(check (cdr (assoc "TOWER_TEST" (get-environment-variables))) => "yes")
(check (< 1.7e9 (current-second) 1e10) => #t)
(check (inexact? (current-second)) => #t)
(check (exact-integer? (current-jiffy)) => #t)
(check (let* ((a (current-jiffy)) (b (current-jiffy))) (<= a b)) => #t)
(check (> (jiffies-per-second) 0) => #t)
(check (and (memq 'r7rs (features)) #t) => #t)
;; exit runs the after thunks: the counts are printed by one of them
(dynamic-wind (lambda () #f) (lambda () (call/cc (lambda (k) (exit)))) finish)
