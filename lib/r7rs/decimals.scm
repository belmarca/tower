;;; decimals.scm -- numbers to text, in radix 10: fixnums and flonums, written right where they are wanted.
;;;
;;; A flonum prints as the shortest decimal number that reads back as the same flonum, and of several such the closest
;;; one. The core finds it with large integers (%shortest-digits in lib/numbers.scm); here is the method "Schubfach" of
;;; Raffaele Giulietti, "The Schubfach way to render doubles" (2020), as Alexander Bolz writes it: three products of 64
;;; and 128 bits. For all numbers it gives the same.

;;; ---------------------------------------------------------------- Digits in memory

;; All of these write from address p on, and return the address behind the last byte. No number needs more than 32 bytes.

(define-primitive (%count-digits (n word)) word ; n >= 0
  (let loop ((count 1) (limit 10))
    (if (unsigned< n limit) count (loop (+ count 1) (* limit 10)))))

;; The last `count' digits of n. Returns the number that the others make.
(define-primitive (%write-digits! (p word) (n word) (count word)) word
  (let loop ((i (- count 1)) (n n))
    (if (< i 0) n
        (begin (store-byte! (+ p i) (+ 48 (remainder n 10))) (loop (- i 1) (quotient n 10))))))

(define-primitive (%write-zeros! (p word) (count word)) word
  (for (i 0 count) (store-byte! (+ p i) 48))
  (+ p count))

(define-primitive (%write-integer! (p word) (n word)) word
  (let* ((negative? (< n 0)) (n (if (eq? negative? #t) (- 0 n) n)) (first (if (eq? negative? #t) (+ p 1) p)) (count (%count-digits n)))
    (if (eq? negative? #t) (store-byte! p 45))
    (%write-digits! first n count)
    (+ first count)))

;; n * 10^e, for n > 0: 120.0, 1.25, 0.00125, 1.25e-7 or 1.0e21. There always is a point: 6.2.7.
(define-primitive (%write-decimal! (p word) (n word) (e word)) word
  (let strip ((n n) (e e))
    (if (= (remainder n 10) 0) (strip (quotient n 10) (+ e 1))
        (let* ((count (%count-digits n)) (point (+ count e))) ; the number is 0.n * 10^point
          (cond ((and (<= count point) (<= point 21))
                 (%write-digits! p n count)
                 (let ((p (%write-zeros! (+ p count) (- point count))))
                   (store-byte! p 46) (store-byte! (+ p 1) 48)
                   (+ p 2)))
                ((and (< 0 point) (<= point 21))
                 (let ((whole (%write-digits! (+ p (+ point 1)) n (- count point))))
                   (store-byte! (+ p point) 46)
                   (%write-digits! p whole point)
                   (+ p (+ count 1))))
                ((and (< -6 point) (<= point 0))
                 (store-byte! p 48) (store-byte! (+ p 1) 46)
                 (let ((p (%write-zeros! (+ p 2) (- 0 point))))
                   (%write-digits! p n count)
                   (+ p count)))
                (else
                 (let ((first (%write-digits! (+ p 2) n (- count 1))) (end (+ p (if (= count 1) 3 (+ count 1)))))
                   (store-byte! p (+ 48 first))
                   (store-byte! (+ p 1) 46)
                   (if (= count 1) (store-byte! (+ p 2) 48))
                   (store-byte! end 101)
                   (%write-integer! (+ end 1) (- point 1)))))))))

;; The same for ordinary code: into the string s from index `start' on, where there must be room for 32 bytes. The
;; result is the index behind the last byte.
(define-primitive (%integer-into! (s value) (start value) (n value)) value
  (let ((bytes (string-object-bytes s)))
    (word->fixnum (- (%write-integer! (+ bytes (fixnum->word start)) (fixnum->word n)) bytes))))
(define-primitive (%decimal-into! (s value) (start value) (n value) (e value)) value
  (let ((bytes (string-object-bytes s)))
    (word->fixnum (- (%write-decimal! (+ bytes (fixnum->word start)) (fixnum->word n) (fixnum->word e)) bytes))))

;;; ---------------------------------------------------------------- The shortest digits

(define-primitive (%high-product (a word) (b word)) word ; the upper 64 bits of 128, without signs
  (let* ((mask #xFFFFFFFF) (a0 (bitwise-and a mask)) (a1 (unsigned-shift-right a 32))
         (b0 (bitwise-and b mask)) (b1 (unsigned-shift-right b 32))
         (x (+ (* a1 b0) (unsigned-shift-right (* a0 b0) 32)))
         (y (+ (* a0 b1) (bitwise-and x mask))))
    (+ (* a1 b1) (+ (unsigned-shift-right x 32) (unsigned-shift-right y 32)))))

;; c times a power of 10 as below, divided by 2^128. If that is no integer, the last bit is 1: "rounded to odd". So comparing
;; two of them gives the right order, although digits are missing.
(define-primitive (%times-power (c word) (high word) (low word)) word
  (let* ((product (* high c)) (sum (+ product (%high-product low c)))
         (result (+ (%high-product high c) (if (unsigned< sum product) 1 0))))
    (if (unsigned< 1 sum) (bitwise-or result 1) result)))

;; The flonum is c * 2^q, and power is that of 10^-k; shift: see below. The answer is n * 10^k as 2 n, or n * 10^(k+1) as 2 n + 1.
;; All is in quarters of 10^k: v is the flonum; what lies between low and high reads back as it. If c is even, the
;; limits do, too, as ties go to even. closer?: below v the next flonum is only half as far away as above.
(define-primitive (%shortest (c value) (closer? value) (shift value) (power value)) value
  (let* ((high-bits (load (string-object-bytes power))) (low-bits (load (+ (string-object-bytes power) 8)))
         (c (fixnum->word c)) (shift (fixnum->word shift)) (odd (bitwise-and c 1)) (c4 (* 4 c))
         (low (+ (%times-power (shift-left (- c4 (if (eq? closer? #t) 1 2)) shift) high-bits low-bits) odd))
         (v (%times-power (shift-left c4 shift) high-bits low-bits))
         (high (- (%times-power (shift-left (+ c4 2) shift) high-bits low-bits) odd))
         (s (shift-right v 2)) (s10 (quotient s 10))
         (down? (<= low (* 40 s10))) (up? (<= (+ (* 40 s10) 40) high)))
    (if (and (>= s 10) (not (eq? down? up?))) ; one of the neighbours with a digit less will do
        (word->fixnum (+ (* 2 (if (eq? up? #t) (+ s10 1) s10)) 1))
        (let ((down? (<= low (* 4 s))) (up? (<= (+ (* 4 s) 4) high)) (middle (+ (* 4 s) 2)))
          (word->fixnum
           (* 2 (if (if (eq? down? up?)
                        (or (> v middle) (and (= v middle) (= (bitwise-and s 1) 1))) ; both, or none: the closest
                        (eq? up? #t))
                    (+ s 1)
                    s)))))))

;; Powers of 10 with 128 bits: 10^e * 2^i, rounded up, where i is such that the first bit is 1. Each is made when it is
;; first needed; if two threads do that at the same time, they make the same. Another processor must see the bytes of a
;; power before the vector has it: x86-64 keeps stores in this order, but a target that does not needs a barrier here.
(define %wide-powers (make-vector 617 #f)) ; for e from -292 to 324
(define (%wide-power e)
  (or (vector-ref %wide-powers (+ e 292))
      (let ((power (%make-wide-power e))) (vector-set! %wide-powers (+ e 292) power) power)))
(define (%make-wide-power e)
  (define (quotient-up a b) (exact:quotient (%exact+ a (%exact- b 1)) b))
  (define (power-of-2 n) (exact:expt 2 n))
  (let* ((p (exact:expt 10 (abs e))) (n (%integer-length p))
         (x (cond ((< e 0) (quotient-up (power-of-2 (+ 127 n)) p))
                  ((<= n 128) (%exact* p (power-of-2 (- 128 n))))
                  (else (quotient-up p (power-of-2 (- n 128))))))
         (s (make-string 16 0)))
    (define (part i) (exact:remainder (exact:quotient x (power-of-2 (* 32 i))) (power-of-2 32)))
    (%set-power! s (part 3) (part 2) (part 1) (part 0))
    s))
(define-primitive (%set-power! (s value) (a value) (b value) (c value) (d value)) void
  (let ((p (string-object-bytes s)))
    (store! p (+ (shift-left (fixnum->word a) 32) (fixnum->word b)))
    (store! (+ p 8) (+ (shift-left (fixnum->word c) 32) (fixnum->word d)))))

;;; ---------------------------------------------------------------- Numbers

;; Write x into s, as above. The factors are log10(2) * 2^22, log10(4/3) * 2^22 and log2(10) * 2^19, so k is the integer below
;; log10 of the distance to the next flonum.
(define (%flonum-into! s start x)
  (define (constant text) (string-copy! s start text 0 6) (+ start 6))
  (define (positive start)
    (let* ((high (bitwise-and (flonum-high x) #x7FFFFFFF)) (biased (shift-right high 20))
           (fraction (+ (* (bitwise-and high #xFFFFF) 4294967296) (flonum-low x)))
           (c (if (eq? biased 0) fraction (+ fraction 4503599627370496))) (q (- (max biased 1) 1075)) ; |x| is c * 2^q
           (closer? (and (eq? fraction 0) (> biased 1)))
           (k (shift-right (- (* q 1262611) (if closer? 524031 0)) 22))
           (n (%shortest c closer? (+ q (shift-right (* (- k) 1741647) 19) 1) (%wide-power (- k)))))
      (%decimal-into! s start (shift-right n 1) (+ k (bitwise-and n 1)))))
  (cond ((not (= x x)) (constant "+nan.0"))
        ((= x +inf.0) (constant "+inf.0"))
        ((= x -inf.0) (constant "-inf.0"))
        (else
         (let ((start (if (%negative-sign? x) (begin (byte-set! s start 45) (+ start 1)) start)))
           (if (= x 0.) (begin (string-copy! s start "0.0" 0 3) (+ start 3)) (positive start))))))

(define-macro (%quick-number? x) `(or (fixnum? ,x) (flonum? ,x)))
(define (%number-into! s start x) (if (fixnum? x) (%integer-into! s start x) (%flonum-into! s start x)))

;; The bytes of any number in radix 10
(define (%number->bytes x)
  (if (%quick-number? x)
      (let* ((s (make-string 32 0)) (end (%number-into! s 0 x))) (substring s 0 end))
      (exact:number->string x)))
