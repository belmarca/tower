;; prelude-r7rs.scm for core programs that start with (exact-numbers): as much of it as the number
;; part of r7rs.py needs. Compared are the same cases, as R7RS programs run by Gambit.

(define (show x)
  (cond ((flonum? x)
         (cond ((not (= x x)) (display "#nan"))
               ((= x (* 2 x)) (display (cond ((= x 0) "#fl0") ((> x 0) "#inf") (else "#-inf"))))
               (else (display "#fl") (write (exact x)))))
        ((pair? x)
         (display "(")
         (let loop ((x x) (n 0))
           (if (= n 60) (display "...")
               (begin (show (car x)) (if (pair? (cdr x)) (begin (display " ") (loop (cdr x) (+ n 1)))))))
         (display ")"))
        ((boolean? x) (display (if x "#t" "#f")))
        (else (write x))))

(define trace '())
(define (attempt thunk) (try thunk (lambda (e) (list 'raised (if (condition? e) 'failed e)))))
(define (try-all f arguments) (map (lambda (l) (attempt (lambda () (apply f l)))) arguments))
(define (bounded n) (if (and (exact? n) (> (+ (abs (numerator n)) (denominator n)) (expt 2 600))) (remainder (numerator n) 1000003) n))
(define (not-zero x) (if (zero? x) 1.5 x))
(define (digits x . radix) (apply number->string x radix))
(define (reads-back? x) (eqv? x (string->number (number->string x))))

(define first-test
  (let ((start (find (lambda (s) (string-prefix? "FIRST_TEST=" s)) (string-split (read-file "/proc/self/environ") #\nul))))
    (if start (string->number (substring start 11 (string-length start))) 0)))
(define (run-test number thunk)
  (if (>= number first-test)
      (begin (display "test ") (display number) (newline)
             (display "value ") (show (attempt thunk)) (newline)
             (display "trace ()") (newline)
             (flush-output))))
