;; Deep recursion that allocates while it returns. Most of these returns do no
;; space test (UNTESTED_RETURN in vm.h): compile with -DCHECK_HEAP to verify that
;; there is always enough. Prints nothing but the last line if good.

(define (size-argument default)
  (let ((args (command-line))) (if (null? args) default (string->number (car args)))))

(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1)) (write (list name 'got got 'wanted wanted)) (newline))))

(define (count-up n) (let loop ((i n) (l '())) (if (= i 0) l (loop (- i 1) (cons i l)))))

;; A pair for each return.
(define (add-one l) (if (null? l) '() (cons (+ 1 (car l)) (add-one (cdr l)))))

;; Flonums, in the word (scale 1.5) and in boxes (1e300), made before and after the call.
(define (scale-before k l) (if (null? l) '() (let ((x (* k (car l)))) (cons x (scale-before k (cdr l))))))
(define (scale-after k l) (if (null? l) '() (let ((rest (scale-after k (cdr l)))) (cons (* k (car l)) rest))))

;; A box returned each time, and nothing kept.
(define (deep-sum k l) (if (null? l) k (+ (deep-sum k (cdr l)) (car l))))

;; Different frames, of several sizes, one inside the other.
(define (mixed a b c l)
  (cond ((null? l) (list a b c))
        ((= (remainder (car l) 3) 0) (cons a (mixed b c (car l) (cdr l))))
        ((= (remainder (car l) 3) 1) (let ((r (mixed c a b (cdr l)))) (vector a b c (car l) r) (cons b r)))
        (else (let* ((r (mixed a b c (cdr l))) (x (* a 1e-300))) (if (> x 1.0) '() (cons c r))))))

(define (check-all n)
  (let ((l (count-up n)))
    (check 'add-one (fold-left + 0 (add-one l)) (+ n (quotient (* n (+ n 1)) 2)))
    (for-each
     (lambda (k)
       (check 'scale (scale-before k l) (scale-after k l))
       (check 'last (last (scale-before k l)) (* k n)))
     '(1.5 1e300))
    (check 'boxed-sum (deep-sum 1e300 l) 1e300)
    (check 'mixed (length (mixed 1 2 3 l)) (+ n 3))))

(for-each check-all '(1 10 100 1000))
(check-all (size-argument 200000))
(display (if (= failures 0) "unwinding: all good" "unwinding: FAILURES"))
(newline)
(exit (if (= failures 0) 0 1))
