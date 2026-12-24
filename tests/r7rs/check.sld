;; What the tests of all sections share. Portable: other implementations of R7RS
;; can run these programs too, to check the tests themselves.
;;
;;   (check e => value)       e must be equal? to the value of an expression
;;   (check-near e => x)      two numbers, up to rounding errors
;;   (check-error e)          e must raise something
;;   (deviation why test ...) tests known to fail in our system, and why
;;   (finish)                 print the counts; the exit status is 1 if a test failed

(define-library (check)
  (export check check-near check-error deviation finish
          check-value check-number check-raises why) ; for Gambit, whose macros are not hygienic about libraries
  (import (scheme base) (scheme write) (scheme process-context))
  (begin
    (define passed 0)
    (define failed 0)
    (define deviations 0)
    (define why #f)                      ; inside of a deviation, a string

    (define (report ok? form expected got)
      (cond ((and ok? (not why)) (set! passed (+ passed 1)))
            (why
             (set! deviations (+ deviations 1))
             (display (if ok? "  deviation that passes, remove the mark: " "  known deviation: "))
             (write form) (display " -- ") (display why) (newline))
            (else
             (set! failed (+ failed 1))
             (display "  FAILED ") (write form)
             (display "\n    expected ") (write expected)
             (display "\n    got      ") (write got) (newline))))

    ;; The value of (thunk), or a list that describes what it raises.
    (define (value-or-error thunk)
      (guard (e ((error-object? e) (list 'error: (error-object-message e) (error-object-irritants e)))
                (#t (list 'raised: e)))
        (thunk)))

    (define (check-value form thunk expected)
      (let ((got (value-or-error thunk))) (report (equal? got expected) form expected got)))
    (define (check-number form thunk expected)
      (let ((got (value-or-error thunk)))
        (report (and (number? got) (<= (abs (- got expected)) (* 1e-12 (max 1 (abs expected))))) form expected got)))
    (define (check-raises form thunk)
      (let ((got (guard (e (#t 'raised)) (list 'value: (thunk))))) (report (eq? got 'raised) form 'raised got)))

    (define-syntax check
      (syntax-rules (=>) ((_ e => expected) (check-value 'e (lambda () e) expected))))
    (define-syntax check-near
      (syntax-rules (=>) ((_ e => expected) (check-number 'e (lambda () e) expected))))
    (define-syntax check-error
      (syntax-rules () ((_ e) (check-raises 'e (lambda () e)))))
    (define-syntax deviation
      (syntax-rules ()
        ((_ reason test ...) (begin (set! why reason) test ... (set! why #f)))))

    (define (finish)
      (display passed) (display " passed, ")
      (display deviations) (display " known deviations, ")
      (display failed) (display " failed") (newline)
      (exit (if (= failed 0) 0 1)))))
