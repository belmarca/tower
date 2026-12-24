;; Operations made with define-primitive are done at run time and never in advance: they stay
;; in what --explain shows, in the same order.

(define-layout (pair-object value 1) (head value) (tail value))
(define-primitive (twice (x value)) value (word->value (+ (value->word x) (value->word x))))
;; The compiler has a procedure of this name, which would say #t.
(define-primitive (small-fixnum? (x value)) value x)

(define (run program x)
  (match program
    ('x x)
    (('twice a) (twice (run a x)))
    (('same a) (small-fixnum? (run a x)))
    (('+ a b) (+ (run a x) (run b x)))
    (_ program)))
(define f (specialize run '(+ (twice 21) (+ (twice x) (same 5)))))

;; One that changes an object: the object must exist by then, and be looked at again.
(define (change a)
  (let* ((p (cons a 2)) (before (car p)))
    (set-pair-object-head! p 7)
    (list before (car p) (cdr p) (map twice p))))
(define (map f p) (list (f (car p)) (f (cdr p))))        ; as a value
(define g (specialize change 1))

(print (f 4) " " (g))
