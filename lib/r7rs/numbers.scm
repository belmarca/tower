;;; numbers.scm -- the numeric tower of R7RS, without complex numbers.
;;;
;;; The core has fixnums, whose overflow is an error, and flonums. We add exact
;;; integers of any size and exact ratios, as records. Both are always reduced:
;;; an integer that fits in a fixnum is a fixnum, a ratio has a denominator of at
;;; least 2. So a program that stays within fixnums never meets the rest.
;;;
;;; The compiler (src/r7rs.scm) emits the fixnum case of + - < = ... in line, and
;;; calls the procedures %r7+ %r7- %r7< %r7=... for the others.
;;;
;;; Procedures whose names start with `r7:' are those of the report. The others
;;; are internal.

(define-record bignum negative? digits)       ; digits: see %big in lib/numbers.scm
(define-record ratnum top bottom)             ; bottom > 1, no common factor

(define %least-fixnum -1152921504606846976)

(define (%integer-exact? x) (or (fixnum? x) (bignum? x)))
(define (%exact? x) (or (fixnum? x) (bignum? x) (ratnum? x)))
(define (r7:number? x) (or (fixnum? x) (flonum? x) (bignum? x) (ratnum? x)))
(define (r7:complex? x) (r7:number? x))
(define (r7:real? x) (r7:number? x))

(define (%check-number x who) (if (r7:number? x) x (%trap who x #f)))

;;; ---------------------------------------------------------------- Exact integers

(define (%negative? n) (if (fixnum? n) (< n 0) (bignum-negative? n)))

;; The digits of the absolute value.
(define (%digits n)
  (cond ((bignum? n) (bignum-digits n))
        ((not (fixnum? n)) (%trap 'integer n #f))
        ((>= n 0) (%big n))
        ((eq? n %least-fixnum) '(0 0 16))
        (else (%big (- n)))))

;; The integer of the given sign and digits: a fixnum if possible.
(define (%integer negative? digits)
  (define (fits? l)                     ; less than 2^60, which is (0 0 16)
    (or (null? l) (null? (cdr l)) (null? (cddr l))
        (and (null? (cdddr l)) (< (caddr l) 16))))
  (cond ((fits? digits)
         (let ((n (fold-right (lambda (d n) (+ (* n 268435456) d)) 0 digits)))
           (if negative? (- n) n)))
        ((and negative? (equal? digits '(0 0 16))) %least-fixnum)
        (else (make-bignum negative? digits))))

(define (%int+ a b)
  (let ((sum (if (and (fixnum? a) (fixnum? b)) (wrap+ a b) #f)))
    ;; It overflowed if its sign is neither that of a nor that of b.
    (if (and sum (>= (bitwise-and (bitwise-xor sum a) (bitwise-xor sum b)) 0))
        sum
        (%add-signed (%negative? a) (%digits a) (%negative? b) (%digits b)))))

(define (%int- a b)
  (let ((d (if (and (fixnum? a) (fixnum? b)) (wrap- a b) #f)))
    (if (and d (>= (bitwise-and (bitwise-xor d a) (bitwise-xor a b)) 0))
        d
        (%add-signed (%negative? a) (%digits a) (not (%negative? b)) (%digits b)))))

(define (%add-signed a-negative? a b-negative? b)
  (cond ((eq? a-negative? b-negative?) (%integer a-negative? (%big+ a b 0)))
        ((< (%big-compare a b) 0) (%integer b-negative? (%big-submul b a 1 0)))
        (else (%integer a-negative? (%big-submul a b 1 0)))))

(define (%int* a b)
  (if (and (fixnum? a) (fixnum? b)
           (< (abs (* (fixnum->flonum a) (fixnum->flonum b))) 1e18)) ; 2^60 is above 1.15e18
      (* a b)
      (%integer (not (eq? (%negative? a) (%negative? b))) (%big* (%digits a) (%digits b)))))

(define (%big* a b)
  (if (null? b)
      '()
      (%big+ (%big*+ a (car b) 0) (%big-cons 0 (%big* a (cdr b))) 0)))

;; (quotient . remainder), truncating.
(define (%int-divide a b who)
  (cond ((eq? b 0) (%trap who a b))
        ((and (fixnum? a) (fixnum? b) (not (eq? b -1))) ; -2^60 / -1 is not a fixnum
         (cons (quotient a b) (remainder a b)))
        (else
         (let ((q+r (%big-long-divide (%digits a) (%digits b))))
           (cons (%integer (not (eq? (%negative? a) (%negative? b))) (car q+r))
                 (%integer (%negative? a) (cdr q+r)))))))

;; Schoolbook division, a digit of the quotient at a time.
(define (%big-long-divide a b)
  (let loop ((l (reverse a)) (q '()) (r '()))
    (if (null? l)
        (cons q r)
        (let ((step (%big-divide (%big-cons (car l) r) b)))
          (loop (cdr l) (%big-cons (car step) q) (cdr step))))))

;; The same for a divisor below 2^30; the remainder is a fixnum.
(define (%big-divide-small a d)
  (let loop ((l (reverse a)) (q '()) (r 0))
    (if (null? l)
        (cons q r)
        (let ((x (+ (* r 268435456) (car l))))
          (loop (cdr l) (%big-cons (quotient x d) q) (remainder x d))))))

(define (%int-gcd a b)
  (if (eq? b 0)
      (if (%negative? a) (%int- 0 a) a)
      (%int-gcd b (cdr (%int-divide a b 'gcd)))))

;;; ---------------------------------------------------------------- Ratios

;; a / b, reduced.
(define (%ratio a b)
  (if (eq? b 0) (%trap '/ a b))
  (let* ((g (%int-gcd a b)) (g (if (%negative? b) (%int- 0 g) g)))
    (let ((a (car (%int-divide a g '/))) (b (car (%int-divide b g '/))))
      (if (eq? b 1) a (make-ratnum a b)))))

(define (%top x) (if (ratnum? x) (ratnum-top x) x))
(define (%bottom x) (if (ratnum? x) (ratnum-bottom x) 1))

;;; ---------------------------------------------------------------- Exactness

(define (r7:exact? x) (if (flonum? x) #f (begin (%check-number x 'exact?) #t)))
(define (r7:inexact? x) (if (flonum? x) #t (begin (%check-number x 'inexact?) #f)))
(define (r7:exact-integer? x) (%integer-exact? x))

(define (r7:inexact x)
  (cond ((flonum? x) x)
        ((fixnum? x) (fixnum->flonum x))
        ((or (bignum? x) (ratnum? x))
         (let ((y (%ratio->flonum (%digits (%top x)) (%digits (%bottom x)))))
           (if (%negative? (%top x)) (- y) y)))
        (else (%trap 'inexact x #f))))

(define (r7:exact x)
  (cond ((not (flonum? x)) (%check-number x 'exact))
        ((not (= (- x x) 0)) (%trap 'exact x #f))    ; infinite or nan
        ((and (< (abs x) 1e18) (= x (flfloor x))) (flonum->fixnum x))
        (else
         ;; x is f * 2^e.
         (let* ((biased (bitwise-and (shift-right (flonum-high x) 20) 2047))
                (fraction (+ (* (bitwise-and (flonum-high x) #xFFFFF) 4294967296) (flonum-low x)))
                (f (%big (if (eq? biased 0) fraction (+ fraction 4503599627370496))))
                (e (- (max biased 1) 1075)))
           (if (>= e 0)
               (%integer (< x 0) (%big-shift f e))
               (%ratio (%integer (< x 0) f) (%integer #f (%big-shift '(1) (- e)))))))))
(define (r7:exact->inexact x) (r7:inexact x))   ; the names of R5RS
(define (r7:inexact->exact x) (r7:exact x))

;;; ---------------------------------------------------------------- Arithmetic

;; Dispatch on the types of two numbers. `ratio' gets numerators and denominators.
(define (%arithmetic who a b integer float ratio)
  (cond ((and (%integer-exact? a) (%integer-exact? b)) (integer a b))
        ((and (%exact? a) (%exact? b)) (ratio (%top a) (%bottom a) (%top b) (%bottom b)))
        ((and (r7:number? a) (r7:number? b)) (float (r7:inexact a) (r7:inexact b)))
        (else (%trap who a b))))

(define (%r7+ a b)
  (if (and (flonum? a) (flonum? b))
      (+ a b)
      (%arithmetic '+ a b %int+ (lambda (a b) (+ a b))
                   (lambda (a b c d) (%ratio (%int+ (%int* a d) (%int* c b)) (%int* b d))))))

(define (%r7- a b)
  (if (and (flonum? a) (flonum? b))
      (- a b)
      (%arithmetic '- a b %int- (lambda (a b) (- a b))
                   (lambda (a b c d) (%ratio (%int- (%int* a d) (%int* c b)) (%int* b d))))))

(define (%r7* a b)
  (if (and (flonum? a) (flonum? b))
      (* a b)
      (%arithmetic '* a b %int* (lambda (a b) (* a b))
                   (lambda (a b c d) (%ratio (%int* a c) (%int* b d))))))

(define (%r7/ a b)
  (if (and (flonum? a) (flonum? b))
      (/ a b)
      (%arithmetic '/ a b %ratio (lambda (a b) (/ a b))
                   (lambda (a b c d) (%ratio (%int* a d) (%int* b c))))))

(define (%reduce who f l unit)
  (cond ((null? l) unit)
        ((null? (cdr l)) (%check-number (car l) who))
        (else (fold-left f (car l) (cdr l)))))

(define (r7:+ . l) (%reduce '+ %r7+ l 0))
(define (r7:* . l) (%reduce '* %r7* l 1))
(define (r7:- a . l)                    ; (- 0.) is -0.
  (cond ((pair? l) (fold-left %r7- a l)) ((flonum? a) (- a)) (else (%r7- 0 a))))
(define (r7:/ a . l) (if (null? l) (%r7/ 1 a) (fold-left %r7/ a l)))

;;; ---------------------------------------------------------------- Comparison

;; -1, 0 or 1, or nan if a or b is, which then compares false with 0. An exact
;; and an inexact number are compared exactly: this keeps = transitive.
(define (%order who a b)
  (cond ((and (fixnum? a) (fixnum? b)) (cond ((< a b) -1) ((eq? a b) 0) (else 1)))
        ((and (flonum? a) (flonum? b)) (cond ((< a b) -1) ((= a b) 0) ((> a b) 1) (else +nan.0)))
        ((and (flonum? a) (%exact? b))
         (cond ((= (- a a) 0) (%order who (r7:exact a) b))
               ((= a a) (if (> a 0) 1 -1))
               (else a)))
        ((and (%exact? a) (flonum? b)) (- (%order who b a)))
        ((and (%exact? a) (%exact? b))
         (let ((d (%int- (%int* (%top a) (%bottom b)) (%int* (%top b) (%bottom a)))))
           (cond ((eq? d 0) 0) ((%negative? d) -1) (else 1))))
        (else (%trap who a b))))

(define (%r7= a b) (= (%order '= a b) 0))
(define (%r7< a b) (< (%order '< a b) 0))
(define (%r7> a b) (> (%order '> a b) 0))
(define (%r7<= a b) (<= (%order '<= a b) 0))
(define (%r7>= a b) (>= (%order '>= a b) 0))

;; Is (ok? x y) true of all neighbours x y in the list a . l? All are compared,
;; even after a failure, in order to check their types.
(define (%chain ok? a l)
  (let loop ((a a) (l l) (result #t))
    (if (null? l) result (loop (car l) (cdr l) (if (ok? a (car l)) result #f)))))

(define (r7:= a . l) (%chain %r7= (%check-number a '=) l))
(define (r7:< a . l) (%chain %r7< (%check-number a '<) l))
(define (r7:> a . l) (%chain %r7> (%check-number a '>) l))
(define (r7:<= a . l) (%chain %r7<= (%check-number a '<=) l))
(define (r7:>= a . l) (%chain %r7>= (%check-number a '>=) l))

(define (r7:zero? x) (if (fixnum? x) (eq? x 0) (%r7= x 0)))
(define (r7:positive? x) (if (fixnum? x) (> x 0) (%r7> x 0)))
(define (r7:negative? x) (if (fixnum? x) (< x 0) (%r7< x 0)))

;; If one argument is inexact, so is the result.
(define (%choose who better? x l)
  (let loop ((x (%check-number x who)) (l l))
    (if (null? l)
        x
        (let* ((y (car l)) (best (if (or (better? y x) (nan? y)) y x)))
          (loop (if (or (flonum? x) (flonum? y)) (r7:inexact best) best) (cdr l))))))
(define (r7:max x . l) (%choose 'max %r7> x l))
(define (r7:min x . l) (%choose 'min %r7< x l))
(define (r7:abs x) (cond ((flonum? x) (if (%negative-sign? x) (- x) x)) ((r7:negative? x) (%r7- 0 x)) (else x)))

;;; ---------------------------------------------------------------- Classes of numbers

(define (r7:rational? x) (or (%exact? x) (and (flonum? x) (= (- x x) 0))))
(define (r7:integer? x)
  (or (%integer-exact? x) (and (flonum? x) (= (- x x) 0) (= x (flfloor x)))))
(define (r7:exact-rational? x) (%exact? x))
(define (r7:finite? x) (if (flonum? x) (= (- x x) 0) (begin (%check-number x 'finite?) #t)))
(define (r7:infinite? x) (infinite? (%check-number x 'infinite?)))
(define (r7:nan? x) (nan? (%check-number x 'nan?)))

(define (r7:odd? n)
  (cond ((fixnum? n) (odd? n))
        ((bignum? n) (odd? (car (bignum-digits n))))
        (else (r7:odd? (%to-exact-integer n 'odd?)))))
(define (r7:even? n) (not (r7:odd? n)))

(define (%to-exact-integer x who)
  (if (r7:integer? x) (r7:exact x) (%trap who x #f)))

;;; ---------------------------------------------------------------- Integer division

;; Apply f to a and b as exact integers. If one was inexact, so is the result.
(define (%integers who a b f)
  (let ((result (f (%to-exact-integer a who) (%to-exact-integer b who))))
    (if (or (flonum? a) (flonum? b)) (r7:inexact result) result)))

(define (r7:truncate-quotient a b)
  (if (and (fixnum? a) (fixnum? b) (> b 0))
      (quotient a b)
      (%integers 'quotient a b (lambda (a b) (car (%int-divide a b 'quotient))))))
(define (r7:truncate-remainder a b)
  (if (and (fixnum? a) (fixnum? b) (> b 0))
      (remainder a b)
      (%integers 'remainder a b (lambda (a b) (cdr (%int-divide a b 'remainder))))))

;; Rounding down, the remainder has the sign of b.
(define (%floor-divide a b who)
  (let ((q+r (%int-divide a b who)))
    (if (or (eq? (cdr q+r) 0) (eq? (%negative? (cdr q+r)) (%negative? b)))
        q+r
        (cons (%int- (car q+r) 1) (%int+ (cdr q+r) b)))))
(define (r7:floor-quotient a b)
  (%integers 'floor-quotient a b (lambda (a b) (car (%floor-divide a b 'floor-quotient)))))
(define (r7:floor-remainder a b)
  (%integers 'modulo a b (lambda (a b) (cdr (%floor-divide a b 'modulo)))))

(define (r7:quotient a b) (r7:truncate-quotient a b))
(define (r7:remainder a b) (r7:truncate-remainder a b))
(define (r7:modulo a b) (r7:floor-remainder a b))
(define (r7:truncate/ a b) (r7:values (r7:truncate-quotient a b) (r7:truncate-remainder a b)))
(define (r7:floor/ a b) (r7:values (r7:floor-quotient a b) (r7:floor-remainder a b)))

(define (r7:gcd . l) (fold-left (lambda (a b) (%integers 'gcd a b %int-gcd)) 0 l))
(define (r7:lcm . l)
  (fold-left (lambda (a b)
               (%integers 'lcm a b
                 (lambda (a b)
                   (if (or (eq? a 0) (eq? b 0))
                       0
                       (r7:abs (%int* a (car (%int-divide b (%int-gcd a b) 'lcm))))))))
             1 l))

;; Of an inexact number: that of the ratio it is equal to.
(define (r7:numerator x) (if (flonum? x) (r7:inexact (%top (r7:exact x))) (%top (%check-number x 'numerator))))
(define (r7:denominator x)
  (if (flonum? x) (r7:inexact (%bottom (r7:exact x))) (%bottom (%check-number x 'denominator))))

;;; ---------------------------------------------------------------- Rounding

(define (r7:floor x)
  (cond ((flonum? x) (floor x))
        ((ratnum? x) (car (%floor-divide (ratnum-top x) (ratnum-bottom x) 'floor)))
        (else (%check-number x 'floor))))
(define (r7:ceiling x) (if (flonum? x) (ceiling x) (r7:- (r7:floor (r7:- x)))))
(define (r7:truncate x) (if (flonum? x) (truncate x) (if (r7:negative? x) (r7:ceiling x) (r7:floor x))))
(define (r7:round x)
  (cond ((flonum? x) (round x))
        ((ratnum? x)
         (let ((n (r7:floor (%r7+ x (%ratio 1 2)))))
           ;; Halfway between two integers, take the even one.
           (if (and (eq? (ratnum-bottom x) 2) (r7:odd? n)) (%int- n 1) n)))
        (else (%check-number x 'round))))

;; The simplest number (that of smallest denominator) that differs from x by at
;; most y.
(define (r7:rationalize x y)
  (define (simplest low high)           ; 0 < low < high
    (let ((n (r7:floor low)))
      (cond ((%r7= n low) n)
            ((%r7< n (r7:floor high)) (%r7+ n 1))
            (else (%r7+ n (%r7/ 1 (simplest (%r7/ 1 (%r7- high n)) (%r7/ 1 (%r7- low n)))))))))
  (define (between low high)
    (cond ((%r7= low high) low)
          ((r7:positive? low) (simplest low high))
          ((r7:negative? high) (r7:- (simplest (r7:- high) (r7:- low))))
          (else 0)))
  (cond ((not (and (r7:finite? x) (r7:finite? y)))
         (cond ((or (nan? x) (nan? y)) +nan.0) ((r7:finite? x) 0.) ((r7:finite? y) x) (else +nan.0)))
        (else
         (let* ((ex (r7:exact x)) (ey (r7:abs (r7:exact y))) (r (between (%r7- ex ey) (%r7+ ex ey))))
           (if (or (flonum? x) (flonum? y)) (r7:inexact r) r)))))

;;; ---------------------------------------------------------------- Powers and roots

(define (r7:square x) (%r7* x x))

(define (r7:expt a b)
  (define (power a n)                   ; n > 0
    (cond ((eq? n 1) a)
          ((r7:even? n) (power (%r7* a a) (car (%int-divide n 2 'expt))))
          (else (%r7* a (power a (%int- n 1))))))
  (cond ((and (%exact? b) (not (ratnum? b)))
         (cond ((eq? b 0) (if (flonum? a) 1. 1))
               ((or (eq? a 1) (eq? a 0) (eq? a -1)) ; or huge exponents would take forever
                (cond ((eq? a 0) (if (%negative? b) (%trap 'expt a b) 0)) ((r7:even? b) 1) (else a)))
               ((%negative? b) (%r7/ 1 (power a (%int- 0 b))))
               (else (power a b))))
        (else (expt (r7:inexact a) (r7:inexact b)))))

;; The greatest s such that s^2 <= n, and n - s^2, as a pair.
(define (%int-sqrt n)
  (define (improve s)                   ; Newton's method, from above
    (let ((t (car (%int-divide (%int+ s (car (%int-divide n s 'sqrt))) 2 'sqrt))))
      (if (%r7< t s) (improve t) s)))
  (let ((s (if (eq? n 0)
               0
               (improve (%integer #f (%big-shift '(1) (quotient (+ (%big-bits (%digits n)) 1) 2)))))))
    (cons s (%int- n (%int* s s)))))

(define (r7:exact-integer-sqrt n)
  (if (or (not (%integer-exact? n)) (%negative? n)) (%trap 'exact-integer-sqrt n #f))
  (let ((s (%int-sqrt n))) (r7:values (car s) (cdr s))))

;; Exact if possible.
(define (r7:sqrt x)
  (define (root n)                      ; or #f
    (let ((s (%int-sqrt n))) (if (eq? (cdr s) 0) (car s) #f)))
  (let ((exact (if (and (%exact? x) (not (r7:negative? x)))
                   (let ((a (root (%top x))) (b (root (%bottom x)))) (if (and a b) (%ratio a b) #f))
                   #f)))
    (or exact (flsqrt (r7:inexact x)))))

;;; ---------------------------------------------------------------- Transcendental functions

;; An exact argument whose result is exact gives it, as in (exp 0).
(define (r7:exp x) (if (eq? x 0) 1 (exp (r7:inexact x))))
(define (r7:log x . base)
  (if (null? base)
      (if (eq? x 1) 0 (log (r7:inexact x)))
      (%r7/ (r7:log x) (r7:log (car base)))))
(define (r7:sin x) (if (eq? x 0) 0 (sin (r7:inexact x))))
(define (r7:cos x) (if (eq? x 0) 1 (cos (r7:inexact x))))
(define (r7:tan x) (if (eq? x 0) 0 (tan (r7:inexact x))))
(define (%leg x) (flsqrt (* (- 1. x) (+ 1. x))))    ; sqrt(1 - x^2)
(define (r7:asin x) (if (eq? x 0) 0 (let ((x (r7:inexact x))) (atan x (%leg x)))))
(define (r7:acos x) (if (eq? x 1) 0 (let ((x (r7:inexact x))) (atan (%leg x) x))))
(define (r7:atan y . x)
  (cond ((null? x) (if (eq? y 0) 0 (atan (r7:inexact y))))
        ((and (eq? y 0) (%exact? (car x)) (r7:positive? (car x))) 0)
        (else (atan (r7:inexact y) (r7:inexact (car x))))))

;;; ---------------------------------------------------------------- Numbers to text

;; The result is a core string; so is the argument of %parse-number.
(define (%number->string x radix)
  (cond ((fixnum? x) (%fixnum->string x radix))
        ((flonum? x) (%flonum->string x))
        ((bignum? x)
         (string-append (if (bignum-negative? x) "-" "") (%big->string (bignum-digits x) radix)))
        ((ratnum? x)
         (string-append (%number->string (ratnum-top x) radix) "/"
                        (%number->string (ratnum-bottom x) radix)))
        (else (%trap 'number->string x #f))))

;; Several digits at a time: as many as fit in a divisor below 2^28.
(define (%big->string digits radix)
  (let widen ((divisor radix) (width 1))
    (if (< (* divisor radix) 268435456)
        (widen (* divisor radix) (+ width 1))
        (let loop ((l digits) (parts '()))
          (let* ((q+r (%big-divide-small l divisor)) (s (%fixnum->string (cdr q+r) radix)))
            (if (null? (car q+r))
                (string-append* (cons s parts))
                (loop (car q+r)
                      (cons (make-string (- width (string-length s)) 48) (cons s parts)))))))))

;;; ---------------------------------------------------------------- Text to numbers

;; The number written in s, or #f. Syntax: [#x #b #o #d] [#e #i] then an integer,
;; ratio, decimal number, infinity or nan.
(define (%parse-number s radix)
  (let ((s (%ascii-downcase s)))
    (let loop ((s s) (radix radix) (exactness #f))
      (if (and (>= (string-length s) 2) (eq? (byte-ref s 0) 35))
          (let ((rest (substring s 2 (string-length s))))
            (case (string-ref s 1)
              ((#\x) (loop rest 16 exactness))
              ((#\d) (loop rest 10 exactness))
              ((#\o) (loop rest 8 exactness))
              ((#\b) (loop rest 2 exactness))
              ((#\e #\i) (if exactness #f (loop rest radix (string-ref s 1))))
              (else #f)))
          (let ((x (or (%parse-ratio s radix)
                       (and (= radix 10)
                            (if (eq? exactness #\e) (%parse-exact-decimal s) (%parse-flonum s))))))
            (cond ((not x) #f)
                  ((eq? exactness #\i) (r7:inexact x))
                  ((and (eq? exactness #\e) (flonum? x)) (if (r7:finite? x) (r7:exact x) #f))
                  (else x)))))))

(define (%ascii-downcase s)
  (let ((r (string-copy s)))
    (do ((i 0 (+ i 1))) ((= i (string-length r)) r)
      (string-set! r i (char-downcase (string-ref r i))))))

(define (%parse-ratio s radix)
  (let ((slash (string-index s #\/)) (end (string-length s)))
    (if slash
        (let ((a (%parse-integer s 0 slash radix #t)) (b (%parse-integer s (+ slash 1) end radix #f)))
          (and a b (not (eq? b 0)) (%ratio a b)))
        (%parse-integer s 0 end radix #t))))

;; The integer written in s from start to end, or #f.
(define (%parse-integer s start end radix sign?)
  (let* ((sign (if (and sign? (< start end)) (byte-ref s start) 0))
         (first (if (or (eq? sign 43) (eq? sign 45)) (+ start 1) start)))
    (let loop ((i first) (n 0))
      (cond ((< i end)
             (let ((d (%digit (byte-ref s i) radix)))
               (if d (loop (+ i 1) (%int+ (%int* n radix) d)) #f)))
            ((= i first) #f)
            ((eq? sign 45) (%int- 0 n))
            (else n)))))

(define (%parse-flonum s)
  (let ((sign (if (> (string-length s) 0) (byte-ref s 0) 0)))
    (%parse-decimal s (if (or (eq? sign 43) (eq? sign 45)) 1 0) (string-length s) (eq? sign 45))))

;; #e1.25e3: the digits without the point, times a power of ten.
(define (%parse-exact-decimal s)
  (and (%parse-flonum s)                ; the syntax is right
       (let* ((e (or (string-index s #\e) (string-length s)))
              (point (or (string-index s #\.) e))
              (exponent (if (< e (string-length s))
                            (%parse-integer s (+ e 1) (string-length s) 10 #t)
                            0))
              (after (max 0 (- e point 1)))
              (digits (string-append (substring s 0 point) (substring s (- e after) e)))
              (n (%parse-integer digits 0 (string-length digits) 10 #t)))
         (and n (%r7* n (r7:expt 10 (%int- exponent after)))))))
