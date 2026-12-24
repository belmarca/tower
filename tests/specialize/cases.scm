;; Partial evaluation must not change what a program does. Each (same e) computes e with
;; and without it and compares the results, or the errors. Compiled, and run by the seed,
;; where `specialized' does nothing.

(include "../../lib/all.scm")            ; for the seed

(define failures 0)
(define tests 0)
(define-macro (same e . more)            ; more: definitions that e uses
  `(let ()
     ,@more
     (compare ',e (outcome (lambda () (specialized ,e))) (outcome (lambda () ,e)))))
(define (outcome thunk)
  (try thunk (lambda (c) (if (condition? c) (list 'error (condition-message c) (map (lambda (x) (if (procedure? x) 'procedure x)) (condition-irritants c))) (list 'raised c)))))
(define (compare form a b)
  (set! tests (+ tests 1))
  (if (not (equal? a b))
      (begin (set! failures (+ failures 1))
             (write form) (print "\n  specialized: " a "\n  plainly:     " b))))

;; What the compiler shall not know
(define (hidden x) (vector-ref (vector x) 0))
(define-macro (dynamic x) `(string->number ,(number->string x)))

;; ---- Loops, known and unknown

(define (power x n) (if (= n 0) 1 (* x (power x (- n 1)))))
(define (power2 x n) (cond ((= n 0) 1) ((= (remainder n 2) 0) (let ((y (power2 x (quotient n 2)))) (* y y))) (else (* x (power2 x (- n 1))))))
(define three (dynamic 3))
(same (power three 5))
(same (power2 three 13))
(same (power 3 three))
(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
(same (fib 10))
(same (fib (* 5 three)))
(define (count-to n) (let loop ((i 0)) (if (= i n) i (loop (+ i 1)))))
(same (count-to 100000))
(same (count-to (* three 100000)))       ; in constant space
(define (even2? n) (if (= n 0) #t (odd2? (- n 1))))
(define (odd2? n) (if (= n 0) #f (even2? (- n 1))))
(same (even2? (* three 100000)))
(define x three)
;; The parameter of the loop and the variable it starts with are not the same.
(same (let loop ((i x)) (if (> i 10) (list i x) (loop (+ i 1)))))
(same (let loop ((i 0) (a 10) (b 5) (s 1.)) (if (< i x) (if (<= (if (= a 1) s b) s) 0 (loop 2 b a a)) b)))

;; ---- Procedures

(define (compose . l) (if (null? l) (lambda (x) x) (lambda (x) ((car l) ((apply compose (cdr l)) x)))))
(same ((compose car cdr (lambda (x) (cons 1 x))) (list x 5)))
(define (curry f . a) (lambda b (apply f (append a b))))
(same ((curry list 1 x) 3 4))
(same (map (curry + x) '(1 2 3)))
(same (apply + x '(1 2 3)))
(define (counter) (let ((n 0)) (lambda () (set! n (+ n 1)) n)))
(same (let ((c (counter)) (d (counter))) (c) (c) (d) (list (c) (d))))
(same (let ((l (map (lambda (i) (let ((n i)) (lambda () (set! n (+ n x)) n))) '(1 2 3)))) (map (lambda (f) (f)) (append l l))))
(same (letrec ((a (lambda (n) (if (> n 100) n (b (* n 2))))) (b (lambda (n) (a (+ n 1))))) (a x)))
;; Closures that nest deeper with each call: continuation-passing style
(define (sum-k l k) (if (null? l) (k 0) (sum-k (cdr l) (lambda (s) (k (+ s (car l)))))))
(same (sum-k (hidden '(1 2 3 4 5)) (lambda (s) (* s 2))))
(same (sum-k '(1 2 3 4 5) (lambda (s) (* s x))))
(same ((lambda (a . rest) (list rest a)) x 2 3))
(same ((lambda (a b) a) x))              ; wrong number of arguments
(same ((hidden car) (hidden 5)))

;; ---- State

(same (let ((v (vector 1 2 3))) (vector-set! v 1 x) (vector-set! v 0 (vector-ref v 1)) (list (vector-ref v 0) (vector-ref v 2) v)))
(same (let ((v (make-vector 4 0))) (let loop ((i 0)) (if (< i 4) (begin (vector-set! v i (* i x)) (loop (+ i 1))))) v))
(same (let ((v (make-vector 4 0))) (vector-set! v x 1) v))
(same (let ((v (make-vector 4 0))) (vector-set! v 9 1) v))
(define kept '())
(define (keep! x) (set! kept (cons x kept)) x)
(same (let* ((p (cons 1 2)) (q (list p p))) (keep! p) (set-car! p x) (list (eq? (car q) (cadr q)) (car (car kept)) q)))
(same (let ((p (cons 1 2))) (set-cdr! p (cons x '())) (hidden (begin (set-car! (cdr p) 7) p))))
(same (let ((p (list 1 2 3))) (let loop ((l p)) (if (pair? l) (begin (set-car! l (+ x (car l))) (loop (cdr l))))) p))
(same (let ((p (cons 1 2))) (if (= x 3) (set-car! p 5) (set-cdr! p 6)) (list (car p) (cdr p))))
(same (let ((n 0)) (for-each (lambda (i) (if (< i x) (set! n (+ n i)))) (hidden '(1 2 3 4))) n))
(same (let ((ring (list 1 2 x))) (set-cdr! (cddr ring) ring) (list (car (cdddr ring)) (cadddr (cdddr ring)))))
(define-record point x y)
(same (let ((p (make-point 1 x))) (set-point-x! p (+ (point-x p) 1)) (list (point? p) (point? x) (point-x p) (point-y p))))
(same (point-x (list x)))
(same (let ((p (keep! (make-point 1 x)))) (set-point-x! p 9) (point-x (car kept))))

;; ---- Errors, call/cc

(same (vector-ref '#(1 2 3) x))
(same (car (cdr (list x))))
(same (error "no good:" x '(a b)))
(same (try (lambda () (+ x (raise 'oops))) (lambda (c) (list c x))))
(same (call/cc (lambda (k) (for-each (lambda (i) (if (= i x) (k (* i 100)))) '(1 2 3 4)) 'none)))
(same (let ((n 0) (k #f)) (call/cc (lambda (c) (set! k c))) (set! n (+ n 1)) (if (< n x) (k #f)) n))
(same (let ((v (vector 0)) (k #f) (times 0))
        (let ((r (call/cc (lambda (c) (set! k c) 1))))
          (vector-set! v 0 (+ (vector-ref v 0) r)) (set! times (+ times 1))
          (if (< times 4) (k times) (list times (vector-ref v 0))))))

;; ---- Which object is it? What follows the `if' is compiled once if both values look the same;
;; but then u is not always w.

(define three-or-false (list 3 #f))
(define published '())
(define (publish! x) (set! published x))                         ; from here on, x exists at run time
(define-macro (many . l) `(list ,@l (list ,@l ,@l ,@l) ,@l ,@l ,@l))       ; too much to be copied
(define-macro (same-for-both e) `(for-each (lambda (p) (same ,e)) three-or-false))
(define secret (list (lambda (x) x)))
(set! secret (list (lambda (x) x)))
(define (opaque x) ((car secret) x))
(define (first-of w u) (if (null? w) '() (many (car w) (car u) (eq? w u))))
(define-record place x y z)
(same-for-both (let* ((u (cons (opaque p) 1)) (w (if p u (cons (opaque 2) 1)))) (many (car w) (car u) (eq? w u))))
(same-for-both (let* ((u (cons (opaque p) 1)) (w (if p u (cons (opaque 2) 1)))) (set-car! w 6) (many (car w) (car u))))
(same-for-both (let* ((u (cons (opaque p) 1)) (w (if p u (cons (opaque 2) 1)))) (set-car! u 6) (many (car w) (car u))))
(same-for-both (let ((u (list p 5))) (publish! u) (let ((w (if p u (opaque (list 7 8))))) (many (car w) (car u) (eq? w u)))))
(same-for-both (let ((u (list p 5))) (publish! u) (let ((w (if p u (opaque (list 7 8))))) (set-car! u 6) (many (car w) (car u)))))
(same-for-both (let ((u (list p 5))) (publish! u) (let ((w (if p u (cadr u)))) (many (car u) w))))
(same-for-both (let ((u (list p 5))) (publish! u) (let ((w (if p (list u) (list (opaque (list 7 8)))))) (many (caar w) (car u)))))
(same-for-both (let ((u (list p 5))) (publish! u) (let ((w (if p (lambda () u) (let ((z (opaque (list 7 8)))) (lambda () z))))) (many (car (w)) (car u)))))
(same-for-both (let ((u (make-place p 5 6))) (publish! u) (let ((w (if (null? u) u (place-z u)))) (many (place-x u) w))))
(same-for-both (let* ((u (cons (opaque p) 1)) (w (if p u (begin (publish! u) (cons (opaque 2) 1))))) (many (car w) (car u) (eq? w u))))
(same-for-both (let* ((u (cons (opaque p) 1)) (v (cons (opaque 2) 1)) (a (first-of u u)) (b (first-of v u))) (list a b (car u))))
(same-for-both (let* ((u (list p 5)) (v (opaque (list 7 8)))) (publish! u) (let* ((a (first-of (if p u v) u)) (b (first-of (if p v u) u))) (list a b (car u)))))
(same-for-both (let ((u (cons (opaque p) 1))) (let loop ((i (opaque 3)) (w u)) (if (= i 0) (many (car w) (car u) (eq? w u)) (loop (- i 1) (if p u (cons i 1)))))))
(same-for-both (let ((u (list (opaque p) 1))) (publish! u) (let loop ((i (opaque 3)) (w u)) (if (= i 0) (many (car w) (car u) (eq? w u)) (loop (- i 1) (if p u (list i 1)))))))

;; ---- Operations made with define-primitive are done at run time, never in advance. The compiler
;; has a procedure of its own called list-tail-from-end, which must not be taken for this one.

(define-primitive (twice (x value)) value (word->value (+ (value->word x) (value->word x))))
(define-primitive (list-tail-from-end (x value)) value x)
(define-primitive (put-seven! (p value)) void (store! (+ (address p) 0) (value->word 7)))
(same (list (twice 21) (twice x) (+ (twice 3) 1) (list-tail-from-end 5) (map twice '(1 2))))

;; ---- Numbers and constants

(same (let deep ((n 3) (x -0.)) (if (= n 0) x (+ (* (deep (- n 1) x) .5) x))))
(same (list (eqv? 0. -0.) (= 0. -0.) (/ 1. (* x -0.)) (* 1152921504606846975 x)))
(same (let loop ((i 0) (l '())) (if (< i 5) (loop (+ i 1) (cons (if (= (remainder i 2) 0) i 'odd) l)) l)))
(define unset (hidden #f))
(same (let ((t unset)) (if t t 'nothing)))
(same (let ((t x)) (if t t 'nothing)))
(same (case x ((1 2) 'low) ((3 4) 'middle) (else 'high)))
(same (match (list x 'a "b") ((3 'a s) (list 'yes s)) (_ 'no)))
(same (string-append "a" (number->string x) "b"))
(same (list-ref '(a b c d) x))

;; ---- Hints change nothing

(same (power (as-unknown 3) 4))
(same (let loop ((i 0)) (if (< i 3) (begin (as-known i) (loop (+ i 1))) i)))
(same ((as-named 'f (lambda (y) (+ x y))) 1))

(print "specialized: " tests " tests, " failures " failures")
(exit (if (= failures 0) 0 1))
