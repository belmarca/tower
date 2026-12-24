;;; numbers.scm -- the numeric tower of R7RS, without complex numbers.
;;;
;;; It is that of lib/exact.scm: exact integers of any size, exact ratios, and flonums.
;;; Here are only the names that R7RS programs know them by, and what R7RS has besides.
;;;
;;; The compiler (src/r7rs.scm) emits the fixnum and flonum cases of + - < = ... in line,
;;; and calls the procedures %r7+ %r7- %r7< %r7=... for the others.

;; (%exact-names (f . parameters) ...): the procedure r7:f is exact:f.
(define-macro (%exact-names . headers)
  (cons 'begin
        (map (lambda (header)
               (let ((name (symbol->string (car header))) (params (cdr header)))
                 (define (call l) (if (list? params) (cons (car l) params) (cons 'apply (append l (%rest-arguments params)))))
                 (list 'define (cons (string->symbol (string-append "r7:" name)) params)
                       (call (list (string->symbol (string-append "exact:" name)))))))
             headers)))
(define (%rest-arguments params) (if (pair? params) (cons (car params) (%rest-arguments (cdr params))) (list params)))

(define (%r7+ a b) (%exact+ a b))
(define (%r7- a b) (%exact- a b))
(define (%r7* a b) (%exact* a b))
(define (%r7/ a b) (%exact/ a b))
(define (%r7= a b) (%exact= a b))
(define (%r7< a b) (%exact< a b))
(define (%r7> a b) (%exact> a b))
(define (%r7<= a b) (%exact<= a b))
(define (%r7>= a b) (%exact>= a b))

(%exact-names
  (+ . l) (* . l) (- a . l) (/ a . l) (= a . l) (< a . l) (> a . l) (<= a . l) (>= a . l)
  (max a . l) (min a . l) (gcd . l) (lcm . l) (log x . base) (atan y . x)
  (number? x) (rational? x) (integer? x) (exact? x) (inexact? x) (exact-integer? x) (exact-rational? x)
  (finite? x) (infinite? x) (nan? x) (zero? x) (positive? x) (negative? x) (odd? n) (even? n)
  (exact x) (inexact x) (exact->inexact x) (inexact->exact x)
  (abs x) (square x) (quotient a b) (remainder a b) (modulo a b)
  (floor-quotient a b) (floor-remainder a b) (truncate-quotient a b) (truncate-remainder a b)
  (numerator x) (denominator x) (floor x) (ceiling x) (truncate x) (round x) (rationalize x y)
  (expt a b) (sqrt x) (exp x) (sin x) (cos x) (tan x) (asin x) (acos x))

(define (r7:complex? x) (exact:number? x))
(define (r7:real? x) (exact:number? x))
(define (r7:truncate/ a b) (r7:values (exact:quotient a b) (exact:remainder a b)))
(define (r7:floor/ a b) (r7:values (exact:floor-quotient a b) (exact:modulo a b)))
(define (r7:exact-integer-sqrt n) (let ((s (exact:exact-integer-sqrt n))) (r7:values (car s) (cdr s))))
