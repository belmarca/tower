;;; js-decimals.scm -- numbers to text for the JavaScript back end (--js), in place of lib/decimals.scm.
;;;
;;; There are no untagged words in memory for JavaScript, so the core Schubfach printer does not apply: flonums are
;;; printed with the Burger-Dybvig algorithm that the core used before, and written into strings with byte operations.

(define (%flonum->string x)
  (cond ((not (= x x)) "+nan.0")
        ((= x +inf.0) "+inf.0")
        ((= x -inf.0) "-inf.0")
        ((%negative-sign? x) (string-append "-" (%positive->string (- x))))
        (else (%positive->string x))))

(define (%positive->string x)
  (cond ((= x 0) "0.0")
        ((and (<= 1e-7 x) (< x 1e15)) (%try-short x))
        (else (%shortest-digits x %format-decimal))))

;; If x is a decimal number d / 10^k with d < 10^15 and k <= 22, then that is
;; what we get by rounding x * 10^k, since the error of the product is well
;; below 1/2; and the division, of two exact numbers, gives x back. The first k
;; that works has the fewest digits.
(define (%try-short x)
  (let loop ((k 0))
    (let ((d (if (> k 22) 1e15 (flfloor (+ (* x (vector-ref %powers-of-10 k)) 0.5)))))
      (cond ((>= d 1e15) (%shortest-digits x %format-decimal))
            ((= (/ d (vector-ref %powers-of-10 k)) x) (%format-decimal (flonum->fixnum d) (- k)))
            (else (loop (+ k 1)))))))

;; Text of the number n * 10^e, n > 0.
(define (%format-decimal n e)
  (if (eq? (remainder n 10) 0)
      (%format-decimal (quotient n 10) (+ e 1))
      (let ((s (%fixnum->string n 10)))
        (let ((len (string-length s)))
          (let ((point (+ len e)))      ; the number is 0.s * 10^point
            (cond ((and (< 0 point) (<= point 21))
                   (if (<= len point)
                       (string-append s (make-string (- point len) 48) ".0")
                       (string-append (substring s 0 point) "." (substring s point len))))
                  ((and (< -6 point) (<= point 0))
                   (string-append "0." (make-string (- point) 48) s))
                  (else
                   (string-append (substring s 0 1) (cond ((> len 1) ".") (%gambit-exponents? "") (else ".0")) (substring s 1 len)
                                  "e" (%fixnum->string (- point 1) 10)))))))))

;; Free-format printing, after Burger and Dybvig, "Printing floating-point
;; numbers quickly and accurately" (1996). Calls (k n e): x prints as n * 10^e.
;;
;; x is r/s. Any number strictly between (r - low)/s and (r + high)/s reads as
;; x, where low and high are half the distances to the neighbours of x; so do
;; the ends of this interval if the mantissa is even, as ties go to even. We
;; generate digits until what we have is inside the interval.
(define (%shortest-digits x k)
  (let ((biased (shift-right (flonum-high x) 20))
        (fraction (+ (* (bitwise-and (flonum-high x) #xFFFFF) 4294967296) (flonum-low x))))
    (let ((f (if (eq? biased 0) fraction (+ fraction 4503599627370496))) ; x = f * 2^e
          (e (- (max biased 1) 1075))
          ;; Below a power of 2, neighbours are twice as close as above.
          (narrow (if (and (eq? fraction 0) (> biased 1)) 1 0)))
      (let ((scale (%decimal-exponent (+ e (%fixnum-bits f) -1))))
        ;; Multiply everything by 2^(1+narrow), to have integers; and either s, or
        ;; the others, by a power of 10 such that r/s < 10 or so.
        (define (up a) (%big*10^ (%big-shift a (max e 0)) (max (- scale) 0)))
        (%generate-digits (up (%big (shift-left f (+ 1 narrow))))
                          (%big*10^ (%big-shift '(1) (+ 1 narrow (max (- e) 0))) (max scale 0))
                          (up '(1))
                          narrow
                          (eq? (bitwise-and f 1) 0)
                          scale
                          k)))))

;; floor(log10(2^n)), roughly: it may be one less than floor(log10 x), for x
;; between 2^n and 2^(n+1). 1233/4096 is log10(2) to 5 digits.
(define (%decimal-exponent n) (shift-right (* n 1233) 12))

;; Digits of r/s, the first of weight 10^scale; it can be 0. closed?: the ends of
;; the interval belong to it.
(define (%generate-digits r s low narrow closed? scale k)
  (define (high low) (if (eq? narrow 0) low (%big+ low low 0)))
  (define (inside? order) (if closed? (<= order 0) (< order 0)))
  (define (loop r low scale n)
    (let ((q+r (%big-divide r s)))
      (let ((n (+ (* n 10) (car q+r))) (r (cdr q+r)))
        (let ((down? (inside? (%big-compare r low)))               ; n is close enough
              (up? (inside? (%big-compare s (%big+ r (high low) 0))))) ; n + 1 is
          (cond ((and down? up?)        ; take the closest, or the even one
                 (let ((order (%big-compare (%big+ r r 0) s)))
                   (k (if (or (< order 0) (and (= order 0) (even? n))) n (+ n 1)) scale)))
                (down? (k n scale))
                (up? (k (+ n 1) scale))
                (else (loop (%big*+ r 10 0) (%big*+ low 10 0) (- scale 1) n)))))))
  (let ((s10 (%big*+ s 10 0)))
    (if (inside? (%big-compare s10 (%big+ r (high low) 0)))
        (%generate-digits r s10 low narrow closed? (+ scale 1) k) ; scale was too low
        (loop r low scale 0))))


(define (%number-into! s start x)
  (let ((t (if (fixnum? x) (%fixnum->string x 10) (%flonum->string x))))
    (let loop ((i 0))
      (if (< i (string-length t))
          (begin (byte-set! s (+ start i) (byte-ref t i)) (loop (+ i 1)))))
    (+ start (string-length t))))

(define (%number->bytes x) (if (fixnum? x) (%fixnum->string x 10) (%flonum->string x)))
