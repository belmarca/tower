;; Programs that were once compiled wrongly. Each check prints nothing if good.

(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1))
             (write (list name 'got got 'wanted wanted))
             (newline))))

;; A local definition hides a macro of the same name.
(define-macro (twice x) (list '+ x x))
(define (hide) (define (twice x) (* x 10)) (twice 4))
(check 'local-definition-hides-macro (hide) 40)
(check 'macro-still-there (twice 4) 8)

;; Negation is not subtraction from 0.
(check 'negative-zero (number->string (- 0.)) "-0.0")
(check 'negative-zero-first-class (number->string (apply - '(0.))) "-0.0")

;; Closures that refer to each other, of which some do not exist yet when the
;; first is made.
(define (mutual n k)
  (letrec ((even (lambda (i) (if (= i 0) (list 'even n) (odd (- i 1)))))
           (odd (lambda (i) (if (= i 0) (list 'odd n) (even (- i 1))))))
    (let ((l (list even odd))) ((car l) k))))
(check 'mutual-closures (list (mutual 1 10) (mutual 2 7)) '((even 1) (odd 2)))

;; The smallest fixnum converts from a flonum.
(check 'smallest-fixnum (flonum->fixnum -1152921504606846976.) -1152921504606846976)

(check 'first-class-record (record? (apply %record (list 'type 1 2 3))) #t)

(display (if (= failures 0) "regressions: all good" "regressions: FAILURES"))
(newline)
(exit (if (= failures 0) 0 1))
