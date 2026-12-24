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

;; Arithmetic mixing fixnums, flonums in the word, and boxed ones, where the
;; compiler knows some of the types and keeps doubles unboxed.
(define (sum-products l)                 ; the product may be a fixnum, but is only used as a double
  (let loop ((l l) (sum 0.0))
    (if (null? l) sum (loop (cdr l) (+ sum (* (car (car l)) (cdr (car l))))))))
(check 'product-used-as-double (sum-products '((2 . 3) (0.5 . 4) (3 . 0.5) (1e300 . 1e-300))) 10.5)
(check 'boxed-sum (sum-products '((1e200 . 1e100) (1 . 1))) 1e300)
(define (trapped thunk) (try thunk (lambda (c) 'trapped)))
(check 'overflow-used-as-double
       (trapped (lambda () (sum-products (list (cons 1000000000000 1000000000000))))) 'trapped)
(check 'not-a-number (trapped (lambda () (sum-products '((1 . a))))) 'trapped)
(check 'exact-quotient-used-as-double ((lambda (a b) (+ 0.5 (/ a b))) 6 3) 2.5)
(define (compare x) (list (< x 1.5) (= x 2.0) (> 3.0 x)))
(check 'mixed-comparisons (map compare '(1 2 2.0 4)) '((#t #f #t) (#f #t #t) (#f #t #t) (#f #f #f)))

;; Record types are remembered along a path, but not confused.
(define-record cat name)
(define-record dog name)
(define (name-of x) (if (cat? x) (cat-name x) (dog-name x)))
(check 'record-types (list (name-of (make-cat 'tom)) (name-of (make-dog 'rex))) '(tom rex))
(check 'wrong-record (trapped (lambda () (name-of (vector 1 2)))) 'trapped)

(display (if (= failures 0) "regressions: all good" "regressions: FAILURES"))
(newline)
(exit (if (= failures 0) 0 1))
