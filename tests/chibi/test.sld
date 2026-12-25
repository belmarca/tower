;; What Chibi's R7RS suite needs of its library (chibi test), written for this purpose: run.sh gives it that name.
;; A failure is a line of output: FAIL [section] expression: expected value, got value.
(define-library (chibi test)
  (export test test-assert test-begin test-end test-error test-values check-value)
  (import (scheme base) (scheme complex) (scheme inexact) (scheme write))
  (begin
    (define passed 0)
    (define failed 0)
    (define sections '())

    (define (test-begin . name) (set! sections (cons (if (pair? name) (car name) "") sections)))
    (define (test-end . name)
      (set! sections (cdr sections))
      (when (null? sections)
        (for-each display (list passed " passed, " failed " failed\n"))))

    ;; The suite expects rounding errors, and says so: "approximate equivalence for floating point numbers".
    (define (near? a b)
      (cond ((and (number? a) (number? b))
             (or (eqv? a b)
                 (and (or (inexact? a) (inexact? b))
                      (real-near? (real-part a) (real-part b)) (real-near? (imag-part a) (imag-part b)))))
            ((and (pair? a) (pair? b)) (and (near? (car a) (car b)) (near? (cdr a) (cdr b))))
            ((and (vector? a) (vector? b)) (near? (vector->list a) (vector->list b)))
            (else (equal? a b))))
    (define (real-near? a b)
      (or (= a b) (and (nan? a) (nan? b))
          (and (finite? a) (finite? b) (<= (abs (- a b)) (* 1e-5 (max 1e-5 (abs a) (abs b)))))))

    (define (check-value form expected thunk)
      (let ((got (guard (e (#t (list 'raised (if (error-object? e) (cons (error-object-message e) (error-object-irritants e)) e))))
                   (thunk))))
        (cond ((near? got expected) (set! passed (+ passed 1)))
              (else
               (set! failed (+ failed 1))
               (display "FAIL [") (display (car sections)) (display "] ")
               (write form) (display ": expected ") (write expected) (display ", got ") (write got) (newline)))))

    (define-syntax test
      (syntax-rules ()
        ((_ name expected e) (check-value 'e expected (lambda () e)))
        ((_ expected e) (check-value 'e expected (lambda () e)))))
    (define-syntax test-assert
      (syntax-rules ()
        ((_ name e) (check-value name #t (lambda () (if e #t #f))))
        ((_ e) (check-value 'e #t (lambda () (if e #t #f))))))
    (define-syntax test-values
      (syntax-rules ()
        ((_ expected e) (test (call-with-values (lambda () expected) list) (call-with-values (lambda () e) list)))))
    (define-syntax test-error
      (syntax-rules ()
        ((_ name e) (test-error e))
        ((_ e) (check-value 'e 'an-error (lambda () (guard (c (#t 'an-error)) e))))))))
