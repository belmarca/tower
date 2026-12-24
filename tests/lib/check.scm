;;; check.scm -- what all the test programs share. Includes the library.

(include "../../lib/all.scm")

(define checks 0)
(define failures 0)

(define (fail! what expected got)
  (set! failures (+ failures 1))
  (when (< failures 20)
    (display "FAIL ") (write-limited what (current-output) 8 40) (newline)
    (display "  expected ") (write-limited expected (current-output) 8 40) (newline)
    (display "  got      ") (write-limited got (current-output) 8 40) (newline)))

(define (check-value what got expected)
  (set! checks (+ checks 1))
  (unless (equal? got expected) (fail! what expected got)))

;; (check expression expected-value)
(define-macro (check e expected)
  `(check-value ',e (try (lambda () ,e) (lambda (c) (list 'error (condition->string c)))) ,expected))

;; (check-error expression text): it must signal an error whose message contains text.
(define-macro (check-error e text)
  `(let ((message (try (lambda () (list 'value: ,e)) condition->string)))
     (set! checks (+ checks 1))
     (unless (and (string? message) (string-search message ,text))
       (fail! ',e (list 'error ,text) message))))

(define (finish)
  (print checks " checks, " failures " failures")
  (exit (if (= failures 0) 0 1)))

;; Given the argument "full", do the tests that are long or strain the system.
(define full? (member "full" (command-line)))

;;; ---------------------------------------------------------------- Random data

;; A linear congruential generator, of which we use the high bits.
(define random-state 20261224)
(define (random-seed! n) (set! random-state n))
(define (random n)                      ; 0 <= result < n <= 2^30
  (set! random-state (wrap+ (wrap* random-state -1124059511937040971) 12345))
  (remainder (bitwise-and (shift-right random-state 28) #x3FFFFFFF) n))

(define (random-choice l) (list-ref l (random (length l))))
(define (random-list n f) (map (lambda (i) (f)) (iota (random n))))

(define (random-fixnum)
  (case (random 4)
    ((0) (- (random 20) 10))
    ((1) (random-choice '(1152921504606846975 -1152921504606846976 0 1 -1 4294967296)))
    (else (shift-right (wrap+ (wrap* (random 1073741824) 2147483648) (random 1073741824)) (random 60)))))

;; Any bit pattern, but not nan.
(define (random-flonum)
  (let ((x (case (random 4)
             ((0) (/ (fixnum->flonum (- (random 2000000) 1000000)) (random-choice '(1. 10. 100. 1000. 8.))))
             ((1) (random-choice '(0. -0. 1. .1 1e10 1e21 1e22 1e23 1e-7 5e-324 1.7976931348623157e308 +inf.0 -inf.0)))
             (else (make-flonum (wrap+ (* (random 65536) 65536) (random 65536))
                                (wrap+ (* (random 65536) 65536) (random 65536)))))))
    (if (= x x) x 1.5)))

(define (random-string)
  (let ((s (make-string (random 12) 0)))
    (do ((i 0 (+ i 1))) ((= i (string-length s)) s)
      (byte-set! s i (if (= 0 (random 4)) (random 256) (+ 32 (random 95)))))))

(define (random-symbol)
  (random-choice '(a b foo foo-bar! + - ... <=? x1 %y -> 1+ quote unquote @x lambda a.b)))

(define (random-char)
  (random-choice '(#\a #\Z #\space #\newline #\tab #\nul #\return #\( #\) #\; #\" #\' #\x #\x7f #\xe9 #\x3bb #\x1F600)))

(define (random-datum depth)
  (case (random (if (= depth 0) 7 11))
    ((0) (random-fixnum))
    ((1) (random-flonum))
    ((2) (random-string))
    ((3) (random-symbol))
    ((4) (random-char))
    ((5) (random-choice '(#t #f)))
    ((6) '())
    ((7) (cons (random-datum (- depth 1)) (random-datum (- depth 1))))
    ((8) (list->vector (random-list 6 (lambda () (random-datum (- depth 1))))))
    ((9) (list (random-choice '(quote quasiquote unquote unquote-splicing)) (random-datum (- depth 1))))
    (else (random-list 6 (lambda () (random-datum (- depth 1)))))))
