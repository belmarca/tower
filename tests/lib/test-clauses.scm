(include "check.scm")

;; Library procedures with a clause for the usual number of operands (`case-lambda') must do the same there as in the
;; general one. That is reached with one operand more, which changes nothing: (map f l m) is like (map g l m m), if g is f
;; that ignores its last argument. Lists are of unequal length, and some operands are wrong.
(define trace '())
(define (note . l) (set! trace (cons l trace)) (length trace))
(define (outcome thunk)                  ; the value or the error, and what has been called with what
  (set! trace '())
  (let ((value (try thunk (lambda (c) (list 'error (condition-kind c) (condition-irritants c) (condition->string c))))))
    (list value (reverse trace))))
(define-macro (same a b) `(check-value (list ',a l m) (outcome (lambda () ,a)) (outcome (lambda () ,b))))

(define (random-operand)
  (let ((l (iota (random 5))))
    (case (random 6)
      ((0) (append l (random 3)))        ; improper, or no list at all
      ((1) (vector l))
      (else l))))
(define (random-number)
  (case (random 8) ((0) 'wrong) ((1) (/ 0. 0.)) ((2 3) (random-flonum)) ((4) (random-fixnum)) (else (random 3))))
(define (some-procedure n)               ; fails now and then
  (lambda l (if (= (length trace) n) (car n) (apply note l))))

(define (test n)
  (let* ((l (random-operand)) (m (random-operand)) (f (some-procedure (random 8))))
    (define (g a b c) (f a b))
    (define (h a b) (f a))
    (same (map f l) (map h l l))
    (same (map f l m) (map g l m m))
    (same (apply map (list f l m)) (map g l m m))
    (same (for-each f l) (for-each h l l))
    (same (for-each f l m) (for-each g l m m))
    (same (apply for-each (list f l m)) (for-each g l m m)))
  (let ((l (random-operand)) (m (random-operand)))
    (same (append l m) (append '() l m))
    (same (apply append (list l m)) (append '() l m)))
  (let ((l (random-number)) (m (random-number)))
    (same (min l m) (min l m m))
    (same (max l m) (max l m m))
    (same (apply min (list l m)) (min l m m)))
  (if (> n 0) (test (- n 1))))
(test (if full? 20000 1000))

(finish)
