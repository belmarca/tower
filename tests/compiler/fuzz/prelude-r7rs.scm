(import (scheme base) (scheme char) (scheme cxr) (scheme write) (scheme inexact) (scheme lazy) (scheme case-lambda)
        (scheme process-context) (scheme read))

;; What the generated R7RS programs need, see r7rs.py. They also run in other
;; Schemes. Where these may differ, the outcome must not show it: how flonums are
;; written, what an error of the system says.

(define (show x)
  (cond ((and (number? x) (inexact? x))
         (cond ((not (= x x)) (display "#nan"))
               ((= x (* 2 x)) (display (cond ((= x 0) "#fl0") ((> x 0) "#inf") (else "#-inf"))))
               (else (display "#fl") (write (exact x)))))
        ((pair? x)
         (display "(")
         (let loop ((x x) (n 0))
           (if (= n 60) (display "...")
               (begin (show (car x))
                      (cond ((pair? (cdr x)) (display " ") (loop (cdr x) (+ n 1)))
                            ((not (null? (cdr x))) (display " . ") (show (cdr x)))))))
         (display ")"))
        ((vector? x) (display "#") (show (vector->list x)))
        ((procedure? x) (display "#<procedure>"))
        ((or (number? x) (symbol? x) (string? x) (boolean? x) (null? x) (bytevector? x)) (write x))
        ((char? x) (display "#char") (write (char->integer x)))
        ((point? x) (display "#<point ") (show (list (point-x x) (point-y x))) (display ">"))
        (else (show (problem x)))))

(define-record-type point (make-point x y) point? (x point-x set-point-x!) (y point-y))

;; An object that was raised: ours as it is; of errors of the system nothing but that they are.
(define (user-error? x) (and (error-object? x) (string? (error-object-message x)) (string=? (error-object-message x) "ours")))
(define (problem x)
  (cond ((user-error? x) (list 'error (error-object-irritants x)))
        ((or (number? x) (symbol? x) (string? x) (pair? x) (null? x) (boolean? x) (vector? x)) x)
        (else 'failed)))

(define trace '())
(define (note! x) (set! trace (cons x trace)) x)
(define steps 0)
(define (tick) (set! steps (- steps 1)) (if (< steps 0) (raise 'too-many-steps)))

(define (attempt thunk) (guard (e (#t (list 'raised (problem e)))) (thunk)))
(define (try-all f arguments) (map (lambda (l) (attempt (lambda () (apply f l)))) arguments))
(define (not-zero x) (if (zero? x) 1.5 x))
(define (opaque x) (let ((v (vector x))) (vector-ref v 0)))
(define (bounded n) (if (and (exact? n) (> (+ (abs (numerator n)) (denominator n)) (expt 2 600))) (remainder (numerator n) 1000003) n))

;; 0.5 and .5, 1.0 and 1. are both good.
(define (digits x . radix)
  (let* ((s (apply number->string x radix)) (n (string-length s))
         (sign (if (and (> n 1) (char=? (string-ref s 0) #\-)) 1 0)))
    (cond ((exact? x) s)
          ((and (> n (+ sign 1)) (char=? (string-ref s sign) #\0) (char=? (string-ref s (+ sign 1)) #\.))
           (string-append (substring s 0 sign) (string-copy s (+ sign 1))))
          (else s))))
(define (reads-back? x) (eqv? x (string->number (number->string x))))

;; `write' into a string. We put bars around a symbol that is not all ASCII, as R7RS 6.13.3 says; Gambit does not.
;; fuzz.py removes them from what is shown, but a program may ask for the length of the string. So such a symbol
;; is read again, which must give the same, and goes into the string without bars.
(define (write-alike x port)
  (define (ascii? s) (let loop ((l (string->list s))) (or (null? l) (and (< (char->integer (car l)) 128) (loop (cdr l))))))
  (if (or (not (symbol? x)) (ascii? (symbol->string x))) (write x port)
      (let ((p (open-output-string)))
        (write x p)
        (if (eq? (read (open-input-string (get-output-string p))) x) (display x port) (display "ANOTHER SYMBOL" port)))))

;; The value of a macro use, which must be that of its expansion by hand.
(define (same number by-macro by-hand)
  (let* ((run (lambda (thunk) (let* ((before trace) (value (attempt thunk)) (noted trace)) (set! trace before) (list value noted))))
         (hand (run by-hand)) (macro (run by-macro)))
    (if (not (equal? hand macro))
        (begin (display "MACRO ") (show number) (display ": ") (show macro) (display " by hand: ") (show hand) (newline)))
    (set! trace (cadr hand))
    (car hand)))

(define first-test (let ((s (get-environment-variable "FIRST_TEST"))) (if s (string->number s) 0)))
(define (run-test number thunk)
  (if (>= number first-test)
      (begin
        (display "test ") (display number) (newline) (flush-output-port)
        (set! trace '())
        (set! steps 2000)
        (let ((value (attempt thunk)))
          (display "value ") (show value) (newline)
          (display "trace ") (show trace) (newline)
          (flush-output-port)))))
