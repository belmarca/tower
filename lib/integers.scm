;;; integers.scm -- exact integers of any size.
;;;
;;; An integer is a fixnum if it fits in one, and else a large integer: an object
;;; with the digits of its absolute value, in base 2^60, and a sign (docs/NUMBERS.md).
;;; Here are the operations on them; those on digits are in lib/digits.scm. The
;;; callers have checked that the arguments are integers.

(define (%integer? x) (if (fixnum? x) #t (bignum? x)))
(define (%negative? n) (if (fixnum? n) (%< n 0) (%negative-bignum? n)))

;; An object with the digits of the absolute value, without leading zeros.
(define (%magnitude n)
  (cond ((bignum? n) n)
        ((eq? n 0) (%make-digits 0))
        ((eq? n -1152921504606846976) (let ((r (%make-digits 2))) (%digit-set! r 1 1) r))
        (else (let ((r (%make-digits 1))) (%digit-set! r 0 (if (%< n 0) (%- 0 n) n)) r))))

;; The integer whose absolute value is the first n digits of r. r is used up.
(define (%finish r n negative?) (%integer-of r (%significant r 0 n) negative?))
(define (%integer-of r n negative?)     ; the same if there are no leading zeros
  (cond ((%< 2 n) (%finish-digits! r n negative?))
        ((eq? n 2)
         (if (if negative? (if (eq? (%digit-ref r 1) 1) (eq? (%digit-ref r 0) 0) #f) #f)
             -1152921504606846976
             (%finish-digits! r n negative?)))
        ((eq? n 0) 0)
        (else (let ((x (%digit-ref r 0))) (if negative? (%- 0 x) x)))))

;;; ---------------------------------------------------------------- Sums and products

(define (%compare-magnitudes a b)
  (let ((an (%digit-count a)) (bn (%digit-count b)))
    (cond ((%< an bn) -1) ((%< bn an) 1) (else (%compare-digits a 0 b 0 an)))))

(define (%compare-integers a b)         ; -1, 0 or 1. A large integer is larger than all fixnums, or smaller
  (cond ((fixnum? a)
         (if (fixnum? b)
             (cond ((%< a b) -1) ((eq? a b) 0) (else 1))
             (if (%negative-bignum? b) 1 -1)))
        ((fixnum? b) (if (%negative-bignum? a) -1 1))
        ((%negative-bignum? a) (if (%negative-bignum? b) (%compare-magnitudes b a) -1))
        (else (if (%negative-bignum? b) 1 (%compare-magnitudes a b)))))

(define (%integer+ a b)
  (cond ((fixnum? a)
         (cond ((bignum? b) (let ((b-negative? (%negative-bignum? b))) (%change-by-fixnum b a b-negative? (not (eq? (%< a 0) b-negative?)))))
               ((%sum-fits? a b) (%+ a b))
               (else (let ((r (%new-digits 2))) (%store-sum! r a b) (%finish-digits! r 2 (%< a 0))))))
        ((fixnum? b) (let ((a-negative? (%negative-bignum? a))) (%change-by-fixnum a b a-negative? (not (eq? (%< b 0) a-negative?)))))
        (else (%add-signed (%negative-bignum? a) a (%negative-bignum? b) b))))
(define (%integer- a b)
  (cond ((fixnum? a)
         (cond ((bignum? b) (let ((b-negative? (%negative-bignum? b))) (%change-by-fixnum b a (not b-negative?) (eq? (%< a 0) b-negative?))))
               ((%difference-fits? a b) (%- a b))
               (else (let ((r (%new-digits 2))) (%store-difference! r a b) (%finish-digits! r 2 (%< a 0))))))
        ((fixnum? b) (let ((a-negative? (%negative-bignum? a))) (%change-by-fixnum a b a-negative? (eq? (%< b 0) a-negative?))))
        (else (%add-signed (%negative-bignum? a) a (not (%negative-bignum? b)) b))))
(define (%negate n) (%integer- 0 n))
(define (%absolute n) (if (%negative? n) (%negate n) n))

(define (%change-by-fixnum a n negative? subtract?) ; |a| + |n| or |a| - |n|, with this sign, for a large integer a
  (let* ((an (%digit-count a)) (r (%new-digits (%+ an 1))))
    (%integer-of r (%change-by-fixnum! r a an n subtract?) negative?)))

(define (%add-signed a-negative? a b-negative? b)
  (let ((an (%digit-count a)) (bn (%digit-count b)))
    (if (%< an bn)
        (%add-shorter b-negative? b bn a-negative? a an)
        (%add-shorter a-negative? a an b-negative? b bn))))
(define (%add-shorter a-negative? a an b-negative? b bn)
  (let ((r (%new-digits (%+ an 1))))
    (if (eq? a-negative? b-negative?)
        (%integer-of r (%magnitude-sum! r a an b bn) a-negative?)
        (let ((n (%magnitude-difference! r a an b bn)))
          (if (%< n 0) (%integer-of r (%- 0 n) b-negative?) (%integer-of r n a-negative?))))))

(define (%integer* a b)
  (cond ((fixnum? a)
         (cond ((bignum? b) (%multiply-by-fixnum b a))
               ((%product-fits? a b) (%* a b))
               (else (let ((r (%new-digits 3))) (%finish-digits! r (%store-product! r a b) (not (eq? (%< a 0) (%< b 0))))))))
        ((fixnum? b) (%multiply-by-fixnum a b))
        (else
         (let ((negative? (not (eq? (%negative-bignum? a) (%negative-bignum? b)))))
           (if (%< (%digit-count a) (%digit-count b))
               (%multiply-magnitudes b a negative?)
               (%multiply-magnitudes a b negative?))))))

(define (%multiply-by-fixnum a n)
  (if (eq? n 0) 0
      (let* ((an (%digit-count a)) (r (%new-digits (%+ an 1))) (count (%multiply-by-fixnum! r a an n)))
        (%integer-of r count (not (eq? (%negative-bignum? a) (%< n 0)))))))

(define (%multiply-magnitudes a b negative?)
  (let* ((an (%digit-count a)) (bn (%digit-count b)) (n (%+ an bn)) (r (%new-digits n)))
    (%multiply! r 0 a 0 an b 0 bn)
    (%integer-of r (if (eq? (%digit-ref r (%- n 1)) 0) (%- n 1) n) negative?)))

;;; ---------------------------------------------------------------- Division

;; To divide by b several times, prepare it once: #(b digits shift zeros inverse), where
;; the digits are those of |b|, shifted to have the highest bit set, without `zeros' zeros
;; at the end. The inverse is made if it is worth it when used many times.
(define (%prepare-divisor b often?)
  (let* ((m (%magnitude b)) (n (%digit-count m))
         (zeros (let loop ((e 0)) (if (eq? (%digit-ref m e) 0) (loop (%+ e 1)) e)))
         (n (%- n zeros)) (d (%make-digits n)) (shift (%- 60 (%digit-bits (%digit-ref m (%+ zeros n -1))))))
    (%shift-up! d 0 m zeros n shift)
    (vector b d shift zeros (if (if often? (%< %repeated-inversion-from n) #f) (%invert d 0 n) #f))))

;; (quotient . remainder), truncating
(define (%divide-by a divisor)
  (let* ((b (vector-ref divisor 0)) (d (vector-ref divisor 1)) (shift (vector-ref divisor 2))
         (zeros (vector-ref divisor 3)) (n (%digit-count d)) (negative? (%negative? a))
         (m (%magnitude a)) (an (%- (%digit-count m) zeros)))
    (if (%< an n)
        (cons 0 a)
        (let* ((qn (%+ (%- an n) 1)) (q (%make-digits qn)) (r (%make-digits (%+ (%digit-count m) 1))))
          (%copy-digits! r 0 m 0 zeros)
          (if (eq? n 1)
              (begin
                (%digit-set! r zeros (%divide-by-digit! q 0 m zeros an (%shift-right (%digit-ref d 0) shift))))
              (begin
                (%digit-set! r (%+ zeros an) (%shift-up! r zeros m zeros an shift))
                (%divide! q 0 r zeros (%+ an 1) d 0 n (vector-ref divisor 4))
                (%shift-down! r zeros r zeros n shift 0)))
          (let ((r (%finish r (%+ zeros n) negative?)))
            (cons (%finish q qn (not (eq? negative? (%negative? b)))) r))))))

;; b is not 0 in any of these.
(define (%integer-divide a b)           ; (quotient . remainder)
  (cond ((if (fixnum? a) (if (fixnum? b) (not (eq? b -1)) #f) #f) ; -2^60 / -1 is not a fixnum
         (cons (quotient a b) (remainder a b)))
        ((%by-hand? a b)
         (let* ((r (%divide-by-hand a b)) (q (%quotient-part r a b))) (cons q (%remainder-part r a b))))
        ((if (bignum? a) (fixnum? b) #f) (let ((q (%integer-quotient a b))) (cons q (%integer-remainder a b))))
        (else (%divide-by a (%prepare-divisor b #f)))))
(define (%integer-quotient a b)
  (cond ((if (fixnum? a) (if (fixnum? b) (not (eq? b -1)) #f) #f) (quotient a b))
        ((if (bignum? a) (fixnum? b) #f)
         (let* ((n (%digit-count a)) (q (%new-digits n)))
           (%divide-by-digit! q 0 a 0 n b)
           (%finish q n (not (eq? (%negative-bignum? a) (%< b 0))))))
        ((%by-hand? a b) (%quotient-part (%divide-by-hand a b) a b))
        (else (car (%divide-by a (%prepare-divisor b #f))))))
(define (%integer-remainder a b)
  (cond ((if (fixnum? a) (if (fixnum? b) (not (eq? b -1)) #f) #f) (remainder a b))
        ((if (bignum? a) (fixnum? b) #f)
         (let ((r (%remainder-by-digit a (%digit-count a) b))) (if (%negative-bignum? a) (%- 0 r) r)))
        ((%by-hand? a b) (%remainder-part (%divide-by-hand a b) a b))
        (else (cdr (%divide-by a (%prepare-divisor b #f))))))

;; Two large integers, of which the first has at least as many digits, and few enough that this is one short step.
(define (%by-hand? a b)
  (if (if (bignum? a) (bignum? b) #f)
      (let ((m (%- (%digit-count a) (%digit-count b)))) (if (%< m 0) #f (%< (%* (%+ m 1) (%digit-count b)) 2500)))
      #f))
;; The digits of the remainder, as many as b has, and after them those of the quotient.
(define (%divide-by-hand a b)
  (let* ((an (%digit-count a)) (r (%new-digits (%+ an 1))))
    (%copy-digits! r 0 a 0 an)
    (%digit-set! r an 0)
    (%divide-in-place! r 0 (%+ an 1) b 0 (%digit-count b))
    r))
(define (%quotient-part r a b)
  (let* ((bn (%digit-count b)) (n (%- (%digit-count r) bn)) (q (%new-digits n)))
    (%copy-digits! q 0 r bn n)
    (%finish q n (not (eq? (%negative-bignum? a) (%negative-bignum? b))))))
(define (%remainder-part r a b) (%finish r (%digit-count b) (%negative-bignum? a)))

;; Rounding down: the remainder has the sign of b.
(define (%rounds-up? r b) (if (eq? r 0) #f (not (eq? (%negative? r) (%negative? b)))))
(define (%integer-floor-divide a b)
  (let* ((q+r (%integer-divide a b)) (r (cdr q+r)))
    (if (%rounds-up? r b) (cons (%integer- (car q+r) 1) (%integer+ r b)) q+r)))
(define (%integer-modulo a b)
  (let ((r (%integer-remainder a b))) (if (%rounds-up? r b) (%integer+ r b) r)))

;;; ---------------------------------------------------------------- Greatest common divisor

(define (%integer-gcd a b)
  (let ((a (%absolute a)) (b (%absolute b)))
    (if (%< (%compare-integers a b) 0) (%reduce-pair b a) (%reduce-pair a b))))

;; a >= b >= 0. Lehmer's algorithm (1938): the first bits of a and b tell the quotients of
;; many steps of Euclid's algorithm. Do them on these, and then all at once on a and b.
(define (%reduce-pair a b)
  (cond ((eq? b 0) a)
        ((fixnum? a) (%digit-gcd a b))
        ((if (fixnum? b) #t (%< (%+ (%digit-count b) 1) (%digit-count a))) (%reduce-pair b (%integer-remainder a b)))
        (else
         (let* ((n (%digit-count a)) (up (%- 60 (%digit-bits (%digit-ref a (%- n 1)))))
                (first-bits             ; the first 59 bits of a, and what is in their place in x
                 (lambda (x)
                   (let ((digit (lambda (e) (if (%< e (%digit-count x)) (%digit-ref x e) 0))))
                     (%half (%fxor (%digit-of (%shift-left (digit (%- n 1)) up))
                                   (%shift-right (digit (%- n 2)) (%- 60 up))))))))
           ;; After some steps, a and b have become s a - t b and v b - u a; or, if their
           ;; number is odd, s b - t a and v a - u b.
           (let loop ((x (first-bits a)) (y (first-bits b)) (s 1) (t 0) (u 0) (v 1) (odd? #f))
             (let* ((q (if (%< u y) (quotient (%+ x (%- s 1)) (%- y u)) 1073741824)) (q (if (%< q 1073741824) q 0))
                    (u2 (%+ t (%* q v))) (v2 (%+ s (%* q u))) (rest (%- x (%* q y))))
               ;; Is q right, whatever the other bits are?
               (cond ((if (eq? q 0) #f (not (%< rest u2))) (loop y rest v u u2 v2 (not odd?)))
                     ((eq? t 0) (%reduce-pair b (%integer-remainder a b))) ; a large q
                     (odd? (%reduce-pair (%combine b s a t n) (%combine a v b u n)))
                     (else (%reduce-pair (%combine a s b t n) (%combine b v a u n))))))))))

;; a s - b t, which is not negative, for a and b of at most n digits.
(define (%combine a s b t n)
  (let ((r (%new-digits n)))
    (if (%< n 2048)
        (%combine-rows! r a s b t 0 n t)
        (let loop ((from 0) (carry t))
          (if (%< from n)
              (let ((to (if (%< (%- n from) 2048) n (%+ from 2048)))) (loop to (%combine-rows! r a s b t from to carry))))))
    (%finish r n #f)))

;;; ---------------------------------------------------------------- Bits: two's complement

(define (%integer-length n)             ; bits needed, without the sign
  (if (fixnum? n)
      (%digit-bits (if (%< n 0) (%fxxor n -1) n))
      (let* ((count (%digit-count n)) (bits (%+ (%* 60 (%- count 1)) (%digit-bits (%digit-ref n (%- count 1))))))
        ;; -2^k needs k bits.
        (if (if (%negative-bignum? n) (eq? (%trailing-zeros n) (%- bits 1)) #f) (%- bits 1) bits))))

(define (%trailing-zeros n)             ; n is not 0
  (if (fixnum? n)
      (%trailing-zero-bits n)
      (let loop ((e 0))
        (let ((x (%digit-ref n e))) (if (eq? x 0) (loop (%+ e 1)) (%+ (%* 60 e) (%trailing-zeros x)))))))

(define (%integer-shift n s)            ; floor(n 2^s)
  (cond ((if (eq? s 0) #t (eq? n 0)) n)
        ((%< 0 s)
         (let* ((m (%magnitude n)) (k (%digit-count m)) (digits (quotient s 60)) (r (%new-digits (%+ k digits 1))))
           (%clear-digits! r 0 digits)
           (%digit-set! r (%+ k digits) (%shift-up! r digits m 0 k (remainder s 60)))
           (%finish r (%+ k digits 1) (%negative? n))))
        ((fixnum? n) (%shift-right n (if (%< s -60) 60 (%- 0 s))))
        (else
         (let* ((s (%- 0 s)) (digits (quotient s 60)) (k (%- (%digit-count n) digits)) (negative? (%negative-bignum? n)))
           (if (%< 0 k)
               (let ((r (%new-digits (%+ k 1))) (exact? (%< (%- s 1) (%trailing-zeros n))))
                 (%shift-down! r 0 n digits k (remainder s 60) 0)
                 (%digit-set! r k 0)
                 (if (if negative? (not exact?) #f) (%add-carry! r 0 (%+ k 1) 1))
                 (%finish r (%+ k 1) negative?))
               (if negative? -1 0))))))

;; Combine the digits of a and b in two's complement: `and', `or' or `xor'. The
;; complement of a digit is 2^60 - 1 minus it; one is added, with carry, to the number.
(define (%integer-bits operation a b)
  (define (combine x y)
    (case operation ((and) (%fxand x y)) ((or) (%fxor x y)) (else (%fxxor x y))))
  (if (if (fixnum? a) (fixnum? b) #f)
      (combine a b)
      (let* ((x (%magnitude a)) (y (%magnitude b)) (xn (%digit-count x)) (yn (%digit-count y))
             (n (%+ (if (%< xn yn) yn xn) 1)) (r (%make-digits n))
             (x-mask (if (%negative? a) 1152921504606846975 0)) (y-mask (if (%negative? b) 1152921504606846975 0))
             (mask (combine x-mask y-mask)))
        (let loop ((e 0) (x-carry (%fxand x-mask 1)) (y-carry (%fxand y-mask 1)) (carry (%fxand mask 1)))
          (if (%< e n)
              (let* ((s (%+ (%fxxor (if (%< e xn) (%digit-ref x e) 0) x-mask) x-carry))
                     (t (%+ (%fxxor (if (%< e yn) (%digit-ref y e) 0) y-mask) y-carry))
                     (u (%+ (%fxxor (combine (%digit-of s) (%digit-of t)) mask) carry)))
                (%digit-set! r e (%digit-of u))
                (loop (%+ e 1) (%carry s) (%carry t) (%carry u)))))
        (%finish r n (not (eq? mask 0))))))

(define (%bit-count n)                  ; of ones if n >= 0, of zeros if n < 0
  (define (count x)                     ; in a digit: sums of 1, 2, 4 ... bits side by side
    (let* ((x (%- x (%fxand (%shift-right x 1) 384307168202282325)))
           (x (%+ (%fxand x 230584300921369395) (%fxand (%shift-right x 2) 230584300921369395)))
           (x (%fxand (%+ x (%shift-right x 4)) 1085102592571150095))
           (x (%+ x (%shift-right x 8))) (x (%+ x (%shift-right x 16))) (x (%+ x (%shift-right x 32))))
      (%fxand x 127)))
  (cond ((%negative? n) (%bit-count (%integer- -1 n))) ; not n
        ((fixnum? n) (count n))
        (else (let loop ((e 0) (sum 0))
                (if (%< e (%digit-count n)) (loop (%+ e 1) (%+ sum (count (%digit-ref n e)))) sum)))))

;;; ---------------------------------------------------------------- Powers and roots

(define (%integer-power a n)            ; a^n, for a fixnum n >= 0
  (cond ((eq? n 0) 1)
        ((if (eq? a 0) #t (eq? a 1)) a)
        ((eq? a -1) (if (eq? (%fxand n 1) 0) 1 -1))
        (else
         ;; Powers of 2 are for free.
         (let* ((zeros (%trailing-zeros a)) (odd (%integer-shift a (%- 0 zeros))))
           (let loop ((bit (%- (%digit-bits n) 2)) (r odd))
             (if (%< bit 0)
                 (%integer-shift r (* zeros n))
                 (let ((r (%integer* r r)))
                   (loop (%- bit 1) (if (eq? (%fxand (%shift-right n bit) 1) 0) r (%integer* r odd))))))))))

;; (s . n - s^2) for the greatest s with s^2 <= n. P. Zimmermann, "Karatsuba square root"
;; (1999): from the root of the first half of the bits, a division gives the others.
(define (%integer-sqrt n)
  (let ((bits (%integer-length n)))
    (cond
      ((fixnum? n)
        (let* ((s (flonum->fixnum (flsqrt (%fixnum->flonum n))))
               (s (if (if (eq? s 1073741824) #t (%< n (%* s s))) (%- s 1) s)) ; the square of 2^30 is no fixnum
               (r (%- n (%* s s))))
          (if (%< (%* 2 s) r) (cons (%+ s 1) (%- r (%+ (%* 2 s) 1))) (cons s r))))
      ((%< bits 121) (let ((s (%root-of-two n))) (cons s (%integer- n (%integer* s s)))))
      (else
        (let* ((k (quotient (%- bits 1) 4)) (down (%- 0 k)) (rest (%low-bits n (%* 2 k)))
               (s+r (%integer-sqrt (%integer-shift n (%* 2 down)))) (s (car s+r))
               (q+u (%integer-divide (%integer+ (%integer-shift (cdr s+r) k) (%integer-shift rest down)) (%integer* 2 s)))
               (q (car q+u)) (s (%integer+ (%integer-shift s k) q))
               (r (%integer- (%integer+ (%integer-shift (cdr q+u) k) (%low-bits rest k)) (%integer* q q))))
          (if (%negative? r)
              (cons (%integer- s 1) (%integer+ r (%integer- (%integer* 2 s) 1)))
              (cons s r)))))))

(define (%low-bits n k)                 ; n modulo 2^k, for n >= 0
  (if (fixnum? n)
      (if (%< k 60) (%fxand n (%- (%shift-left 1 k) 1)) n)
      (let ((digits (quotient k 60)))
        (if (%< digits (%digit-count n))
            (let ((r (%make-digits (%+ digits 1))))
              (%copy-digits! r 0 n 0 (%+ digits 1))
              (%digit-set! r digits (%fxand (%digit-ref r digits) (%- (%shift-left 1 (remainder k 60)) 1)))
              (%finish r (%+ digits 1) #f))
            n))))

;; a^n modulo m, for n >= 0 and m > 0. The result is not negative.
(define (%power-modulo a n m)
  (let ((a (cdr (%integer-floor-divide a m))))
    (cond ((eq? m 1) 0)
          ((eq? n 0) 1)
          ((if (fixnum? m) #t (if (eq? (%fxand (%digit-ref m 0) 1) 0) #t (%< %montgomery-to (%digit-count m))))
           (let ((divisor (%prepare-divisor m #t)))
             (%power-by-windows a n 1 (lambda (x y) (cdr (%divide-by (%integer* x y) divisor))))))
          (else
           ;; Montgomery (1985): x stands for x 2^(60 k) modulo m. So a product must be
           ;; divided by 2^(60 k), which is easier than dividing by m.
           (let* ((k (%digit-count m)) (inverse (%negative-inverse (%digit-ref m 0)))
                  (enter (lambda (x) (cdr (%integer-divide (%integer-shift x (%* 60 k)) m))))
                  (t (%make-digits (%+ (%* 2 k) 2)))
                  (reduce (lambda () (%divide-by-power! t m k inverse)))
                  (times (lambda (x y)
                           (let ((x (%magnitude x)) (y (%magnitude y)))
                             (if (if (eq? (%digit-count x) 0) #t (eq? (%digit-count y) 0))
                                 0
                                 (begin
                                   (if (%< (%digit-count x) (%digit-count y)) (%product-in! t y x) (%product-in! t x y))
                                   (reduce)))))))
             (times (%power-by-windows (enter a) n (enter 1) times) 1))))))
(define %montgomery-to 150)             ; digits

(define (%product-in! t x y)
  (let ((xn (%digit-count x)) (yn (%digit-count y)))
    (%multiply! t 0 x 0 xn y 0 yn)
    (%clear-digits! t (%+ xn yn) (%- (%digit-count t) (%+ xn yn)))))

;; t / 2^(60 k) modulo m
(define (%divide-by-power! t m k inverse)
  (%clear-by-multiples! t m k inverse)
  (let ((r (%new-digits (%+ k 1))))
    (%copy-digits! r 0 t k (%+ k 1))
    (if (if (eq? (%digit-ref r k) 0) (%< (%compare-digits r 0 m 0 k) 0) #f)
        #f
        (%subtract-digits! r 0 r 0 m 0 k 0))
    (%finish r k #f)))

(define (%negative-inverse x)           ; -1/x modulo 2^60, for odd x: each step doubles the bits
  (let loop ((y x) (bits 3))
    (if (%< bits 60) (loop (%* y (%- 2 (%* x y))) (%* 2 bits)) (%digit-of (%- 0 y)))))

;; a^n, w bits of n at a time, for n > 0. `one' is the neutral element of times.
(define (%power-by-windows a n one times)
  (let* ((bits (%integer-length n)) (w (cond ((%< bits 20) 1) ((%< bits 80) 3) ((%< bits 500) 4) (else 5)))
         (powers (make-vector (%shift-left 1 w) one)))
    (%loop (i 1 (%shift-left 1 w)) (vector-set! powers i (times (vector-ref powers (%- i 1)) a)))
    (let loop ((at (%* w (quotient (%- bits 1) w))) (r #f))
      (if (%< at 0)
          r
          (let* ((power (vector-ref powers (%bits-at n at w)))
                 (r (if r (let square ((i 0) (r r)) (if (%< i w) (square (%+ i 1) (times r r)) (times r power))) power)))
            (loop (%- at w) r))))))

(define (%bits-at n at w)               ; n >= 0, w < 60
  (if (fixnum? n)
      (if (%< at 60) (%fxand (%shift-right n at) (%- (%shift-left 1 w) 1)) 0)
      (let* ((e (quotient at 60)) (s (remainder at 60)) (count (%digit-count n))
             (next (if (%< (%+ e 1) count) (%digit-ref n (%+ e 1)) 0)))
        (if (%< e count)
            (%fxand (%fxor (%shift-right (%digit-ref n e) s) (%digit-of (%shift-left next (%- 60 s))))
                    (%- (%shift-left 1 w) 1))
            0))))

;;; ---------------------------------------------------------------- Text

;; In every radix, text is made of chunks: as many characters as fit in a digit. For a
;; radix that is a power of 2, and divides 2^60, the chunks are the digits.
(define (%chunk-width radix)
  (if (eq? radix 10) 18 (%find-chunk-width radix)))
(define (%find-chunk-width radix)
  (let loop ((w 1) (power radix)) (if (%< (quotient 1152921504606846975 radix) power) w (loop (%+ w 1) (%* power radix)))))
(define (%chunk-unit radix width) (if (eq? radix 10) 1000000000000000000 (%integer-power radix width)))
(define (%digit-radix? radix)
  (if (eq? (%fxand radix (%- radix 1)) 0) (eq? (remainder 60 (%- (%digit-bits radix) 1)) 0) #f))

(define %printing-by-hand-to 10)        ; digits
(define %reading-by-hand-to 40)

(define (%integer->string n radix)
  (if (fixnum? n)
      (%fixnum->string n radix)
      (let* ((binary? (%digit-radix? radix)) (width (if binary? (quotient 60 (%- (%digit-bits radix) 1)) (%chunk-width radix)))
             (m (if (%negative? n) (%negate n) n))
             ;; powers: ((divisor . chunks) ...) for radix^width to the 2^i, the largest first
             (powers (if binary? '() (%conversion-powers radix width m)))
             (chunks (cond (binary? (%digit-count m))
                           (else (%+ 1 (quotient (%* 60 (%digit-count m))
                                                 (%- (%digit-bits (%chunk-unit radix width)) 1))))))
             (s (make-string (%+ (%* width chunks) 1) 48)))
        (if binary?
            (%loop (e 0 chunks) (%put-chunk! s (%- (%+ 1 (%* width chunks)) (%* width e)) (%digit-ref m e) radix))
            (%put-integer! s (%+ 1 (%* width chunks)) m radix width powers))
        (let ((start (let loop ((i 0)) (if (eq? (byte-ref s i) 48) (loop (%+ i 1)) i))))
          (if (%negative? n)
              (begin (byte-set! s (%- start 1) 45) (substring s (%- start 1) (string-length s)))
              (substring s start (string-length s)))))))

(define (%conversion-powers radix width m)
  (let loop ((p (%chunk-unit radix width)) (chunks 1) (powers '()))
    (if (%< (%digit-count m) (%* 2 (%digit-count (%magnitude p))))
        (map (lambda (x) (cons (%prepare-divisor (car x) #t) (cdr x))) powers)
        (loop (%integer* p p) (%* 2 chunks)
              (if (%< chunks (quotient %printing-by-hand-to 2)) powers (cons (cons p chunks) powers))))))

;; Write n so that it ends before index `end' of s, which is full of zeros.
(define (%put-integer! s end n radix width powers)
  (cond ((fixnum? n) (%put-chunk! s end n radix))
        ((if (pair? powers) (%< %printing-by-hand-to (%digit-count n)) #f)
         (let ((q+r (%divide-by n (car (car powers)))))
           (%put-integer! s end (cdr q+r) radix width (cdr powers))
           (%put-integer! s (%- end (%* width (cdr (car powers)))) (car q+r) radix width powers)))
        (else
         (let ((x (%new-digits (%digit-count n))) (d (%chunk-unit radix width)))
           (%copy-digits! x 0 n 0 (%digit-count n))
           (if (eq? radix 10)
               (%digits->decimals! s end x (%digit-count n))
           (let loop ((n (%digit-count n)) (end end))
             (if (%< 0 n)
                 (begin
                   (%put-chunk! s end (%divide-by-digit! x 0 x 0 n d) radix)
                   (loop (%significant x 0 n) (%- end width))))))))))

(define (%put-chunk! s end n radix)
  (if (eq? n 0) #f
      (let ((d (remainder n radix)))
        (byte-set! s (%- end 1) (if (%< d 10) (%+ d 48) (%+ d 87)))
        (%put-chunk! s (%- end 1) (quotient n radix) radix))))

;; The natural number written in s from start to end; all characters are digits.
(define (%text->integer s start end radix)
  (let* ((binary? (%digit-radix? radix)) (width (if binary? (quotient 60 (%- (%digit-bits radix) 1)) (%chunk-width radix)))
         (chunk (lambda (start end)
                  (let loop ((i start) (n 0))
                    (if (%< i end) (loop (%+ i 1) (%+ (%* n radix) (%digit (byte-ref s i) radix))) n))))
         (chunks (quotient (%+ (%- end start) width -1) width))
         (chunk-before (lambda (end) (chunk (if (%< (%- end width) start) start (%- end width)) end))))
    (cond ((%< chunks 2) (chunk start end))
          (binary?
           (let ((r (%new-digits chunks)))
             (%loop (e 0 chunks) (%digit-set! r e (chunk-before (%- end (%* width e)))))
             (%finish r chunks #f)))
          (else
           (let ((unit (%chunk-unit radix width)))
             (define (by-hand chunks end) ; the first digits first
               (let ((r (%new-digits chunks)))
                 (if (eq? radix 10)
                     (let* ((at (%- end (%* width chunks))) (n (%decimals->digits! r s (if (%< at start) start at) end)))
                       (%integer-of r n #f))
                 (let loop ((left chunks) (n 0))
                   (if (%< 0 left)
                       (let ((carry (%multiply-digit! r 0 r 0 n unit (chunk-before (%- end (%* width (%- left 1)))))))
                         (if (%< n chunks) (%digit-set! r n carry))
                         (loop (%- left 1) (%significant r 0 (if (%< n chunks) (%+ n 1) n))))
                       (%finish r n #f))))))
             ;; powers: ((unit^k . k) ...), the largest first
             (define (convert chunks end powers)
               (cond ((%< chunks %reading-by-hand-to) (by-hand chunks end))
                     ((%< (cdr (car powers)) chunks)
                      (let* ((k (cdr (car powers))) (high (convert (%- chunks k) (%- end (%* width k)) powers)))
                        (%integer+ (%integer* high (car (car powers))) (convert k end (cdr powers)))))
                     (else (convert chunks end (cdr powers)))))
             (convert chunks end
                      (let loop ((p unit) (k 1) (powers '()))
                        (if (%< k chunks)
                            (loop (if (%< (%* 2 k) chunks) (%integer* p p) p) (%* 2 k) (cons (cons p k) powers))
                            powers))))))))
