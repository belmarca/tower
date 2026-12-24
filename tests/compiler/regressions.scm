;; Programs that were once compiled wrongly. Each check prints nothing if good.
;; The seed can run this file too, and must agree.

(include "../../lib/all.scm")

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

;; Space tests. Each of these used more than the last test had made sure of. With
;; -DCHECK_HEAP that is an error each time, not only where memory runs out.

;; ... in a procedure that allocates nothing but its rest list
(define (dig . l) (if (pair? (car l)) (apply dig (car l)) (car l)))
(define (nest n l) (if (= n 0) l (nest (- n 1) (list l))))
(check 'rest-lists (dig (nest 100000 'bottom)) 'bottom)

;; ... in the body of a loop, and after a call
(define-macro (large-vector x) (cons 'vector (map (lambda (i) (if (even? i) x i)) (iota 1400))))
(define (in-loop n)
  (let loop ((i 0) (sum 0))
    (if (= i n) sum
        (let ((v (large-vector i))) (loop (+ i 1) (+ sum (vector-ref v (remainder i 1400))))))))
(check 'large-loop-body (in-loop 2000) 1579000)
(define (slow-identity x) (if (> x 1000000) (slow-identity (- x 1)) x))
(define (after-call x) (let ((x (slow-identity x))) (vector-ref (large-vector x) 1398)))
(check 'large-after-call
       (let loop ((i 0) (sum 0)) (if (= i 2000) sum (loop (+ i 1) (+ sum (after-call i)))))
       1999000)

;; ... for the boxes of flonums with extreme exponents
(define three (vector 0 0 0))
(define (box-while-returning n x)
  (if (= n 0) 0
      (let ((y (* x 1e-100)))
        (box-while-returning (- n 1) x)
        (vector-set! three 0 y) (vector-set! three 1 y) (vector-set! three 2 y)
        y)))
(for-each (lambda (n) (check 'boxed-flonums (box-while-returning n 1.) 1e-100)) (iota 200 5000))

(display (if (= failures 0) "regressions: all good" "regressions: FAILURES"))
(newline)
(exit (if (= failures 0) 0 1))
