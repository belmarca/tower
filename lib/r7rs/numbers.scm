;;; numbers.scm -- the numeric tower of R7RS.
;;;
;;; It is that of lib/exact.scm: exact integers of any size, exact ratios, and flonums.
;;; Here are only the names that R7RS programs know them by, and what R7RS has besides; complex numbers are in
;;; complex.scm.
;;;
;;; The compiler (src/r7rs.scm) emits the fixnum and flonum cases of + - < = ... in line,
;;; and calls the procedures %exact+ %exact- %exact< %exact=... for the others.

;; (%exact-names (f . parameters) ...): the procedure r7:f is exact:f.
(define-macro (%exact-names . headers)
  (cons 'begin
        (map (lambda (header)
               (let ((name (symbol->string (car header))) (params (cdr header)))
                 (define ours (string->symbol (string-append "r7:" name)))
                 (define exact (string->symbol (string-append "exact:" name)))
                 (if (list? params) (list 'define (cons ours params) (cons exact params))
                     `(define ,ours             ; two or three arguments: maybe the other has a clause for them
                        (case-lambda ((a b) (,exact a b)) ((a b c) (,exact a b c)) (,params (apply ,exact ,@(%rest-arguments params))))))))
             headers)))
(define (%rest-arguments params) (if (pair? params) (cons (car params) (%rest-arguments (cdr params))) (list params)))


(%exact-names
  (+ . l) (* . l) (- a . l) (/ a . l) (= a . l) (< a . l) (> a . l) (<= a . l) (>= a . l)
  (max a . l) (min a . l) (gcd . l) (lcm . l)
  (rational? x) (integer? x) (exact-integer? x) (exact-rational? x)
  (zero? x) (positive? x) (negative? x) (odd? n) (even? n)
  (abs x) (square x) (quotient a b) (remainder a b) (modulo a b)
  (floor-quotient a b) (floor-remainder a b) (truncate-quotient a b) (truncate-remainder a b)
  (numerator x) (denominator x) (floor x) (ceiling x) (truncate x) (round x) (rationalize x y))

(define (r7:real? x) (exact:number? x))
;; They would fail in the division.
(define-macro (%check-integers a b who)
  `(if (not (and (fixnum? ,a) (fixnum? ,b) (> ,b 0)))
       (begin (%to-integer ,a ,who) (if (exact:zero? (%to-integer ,b ,who)) (%trap ,who ,a ,b)))))
(define (r7:truncate/ a b) (%check-integers a b 'truncate/) (r7:values (exact:quotient a b) (exact:remainder a b)))
(define (r7:floor/ a b) (%check-integers a b 'floor/) (r7:values (exact:floor-quotient a b) (exact:modulo a b)))
(define (r7:exact-integer-sqrt n) (let ((s (exact:exact-integer-sqrt n))) (r7:values (car s) (cdr s))))
