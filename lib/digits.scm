;;; digits.scm -- arithmetic on natural numbers of any size, as sequences of digits.
;;;
;;; The design, and the choice between algorithms, is explained in docs/NUMBERS.md.
;;;
;;; A digit is a fixnum from 0 to 2^60 - 1. Digits live in objects made by
;;; %make-digits, the least significant one first. A natural number is a range in
;;; one: the arguments `a j an' mean the an digits of a from index j on. Results are
;;; written into the first arguments, `r i'. They must not overlap the operands,
;;; except where we say so.
;;;
;;; Nothing here checks its arguments: that is done by lib/integers.scm. All
;;; index arithmetic wraps, since that needs no test for overflow. The inner loops, and all that one needs for
;;; numbers of a few digits, are in lib/digit-loops.scm; products of very large ones in lib/digit-transforms.scm.

(define-macro (%+ a . l) (if (null? l) a `(%+ (%wrap+ ,a ,(car l)) . ,(cdr l))))
(define-macro (%- a b) `(%wrap- ,a ,b))
(define-macro (%* a b) `(%wrap* ,a ,b))
(define-macro (%< a b) `(%fx< ,a ,b))
(define-macro (%half n) `(%shift-right ,n 1))

;; For s = a + b + 0 or 1, which wraps, or a - b - 0 or 1: the digit, and what to
;; carry to or borrow from the next one. In both cases the sign tells.
(define-macro (%digit-of s) `(%fxand ,s 1152921504606846975))
(define-macro (%carry s) `(%wrap- 0 (%shift-right ,s 60)))

;; (%loop (var from to) body ...): a loop over indices
(define-macro (%loop range . body)
  (let ((loop (gensym)) (end (gensym)))
    `(let ((,end ,(car (cdr (cdr range)))))
       (let ,loop ((,(car range) ,(car (cdr range))))
         (if (%< ,(car range) ,end)
             (begin ,@body (,loop (%+ ,(car range) 1))))))))

(include "digit-loops.scm")

;;; ---------------------------------------------------------------- Multiplication

;; Sizes, in digits of the smaller factor, from which on the better algorithm for
;; large numbers is faster: found by tests/numbers/tune.scm.
(define %karatsuba-from 48)
(define %square-karatsuba-from 64)
(define %transform-from 700)
(define %square-transform-from 700)

;; r = a b, an >= bn >= 1. r has an + bn digits.
(define (%multiply! r i a j an b k bn)
  (let ((square? (%same-range? a j an b k bn)))
    (cond ((%< bn (if square? %square-karatsuba-from %karatsuba-from))
           (cond (square? (%square-simply! r i a j an))
                 ((%< an 2048) (%multiply-simply! r i a j an b k bn)) ; that is one step for everybody else
                 (else (%multiply-in-pieces! r i a j an b k bn 1024))))
          ((%< bn (if square? %square-transform-from %transform-from))
           (%multiply-with! r i a j an b k bn (%make-digits (%+ (%* 2 an) 128)) 0))
          ((%< (%* 4 bn) an) (%multiply-in-pieces! r i a j an b k bn (%* 2 bn)))
          (else (%multiply-by-transform! r i a j an b k bn)))))

;; For b much shorter than a: multiply it by `size' digits of a at a time.
(define (%multiply-in-pieces! r i a j an b k bn size)
  (%clear-digits! r i (%+ an bn))
  (let ((t (%make-digits (%+ size bn))))
    (let loop ((e 0))
      (if (%< e an)
          (let* ((left (%- an e)) (n (if (%< size left) size left)) (at (%+ i e)))
            (if (%< n bn)
                (%multiply! t 0 b k bn a (%+ j e) n)
                (%multiply! t 0 a (%+ j e) n b k bn))
            (%add-carry! r (%+ at bn n) (%+ i an bn) (%add-digits! r at r at t 0 (%+ bn n) 0))
            (loop (%+ e n)))))))

(define (%same-range? a j an b k bn)
  (if (eq? a b) (if (eq? j k) (eq? an bn) #f) #f))

;; Like %multiply!, when there may be a need for space: t, from index ti on.
(define (%multiply-with! r i a j an b k bn t ti)
  (cond ((%< bn (if (%same-range? a j an b k bn) %square-karatsuba-from %karatsuba-from))
         (%multiply! r i a j an b k bn))
        ((%< (%half (%+ an 1)) bn) (%multiply-karatsuba! r i a j an b k bn t ti))
        (else (%multiply-in-pieces! r i a j an b k bn bn))))

;; With a = a0 + a1 x, b = b0 + b1 x, where x = 2^(60 h):
;;
;;     a b = a0 b0 + (a0 b0 + a1 b1 - (a0 - a1) (b0 - b1)) x + a1 b1 x^2
;;
;; needs three products of numbers half as long, not four (Karatsuba and Ofman,
;; 1962). All that is needed at each level is space for the third one: 2 h digits.
(define (%multiply-karatsuba! r i a j an b k bn t ti)
  (let* ((h (%half (%+ an 1))) (h2 (%* 2 h)) (a1 (%+ j h)) (b1 (%+ k h)) (an1 (%- an h)) (bn1 (%- bn h))
         (square? (%same-range? a j an b k bn)) (after (%+ ti h2))
         (a-sign (%difference! r i a j h a a1 an1))
         (b-sign (if square? a-sign (%difference! r (%+ i h) b k h b b1 bn1))))
    (%multiply-with! t ti r i h r (if square? i (%+ i h)) h t after)
    (%multiply-with! r i a j h b k h t after)
    (%multiply-with! r (%+ i h2) a a1 an1 b b1 bn1 t after)
    ;; Compute the middle part in t, and then add it.
    (let* ((carry (if (eq? a-sign b-sign)
                      (%- 0 (%subtract-digits! t ti r i t ti h2 0))
                      (%add-digits! t ti r i t ti h2 0)))
           (n (%+ an1 bn1))
           (carry (%+ carry (%add-carry! t (%+ ti n) after (%add-digits! t ti t ti r (%+ i h2) n 0))))
           (carry (%+ carry (%add-digits! r (%+ i h) r (%+ i h) t ti h2 0))))
      (%add-carry! r (%+ i h h2) (%+ i an bn) carry))))

;; r = |a - b|, of n digits, where b has m <= n. Returns the sign of a - b: 1 or -1.
(define (%difference! r i a j n b k m)
  (if (if (eq? (%significant a (%+ j m) (%- n m)) 0) (%< (%compare-digits a j b k m) 0) #f)
      (begin (%subtract-digits! r i b k a j m 0)
             (%clear-digits! r (%+ i m) (%- n m))
             -1)
      (begin (%copy-digits! r (%+ i m) a (%+ j m) (%- n m))
             (%subtract-borrow! r (%+ i m) (%+ i n) (%subtract-digits! r i a j b k m 0))
             1)))

(include "digit-transforms.scm")

;;; ---------------------------------------------------------------- Division

;; Divisors must be normalized: their highest bit, of weight 2^59 in the last digit,
;; is set. The callers shift both operands, which does not change the quotient.

;; From here on, dividing a by b means: a[j, j + an) must be less than b 2^(60 (an - bn)).
;; The quotient, of an - bn digits, goes to q, and the remainder replaces the first bn
;; digits of a; the others become 0.

;; By hand, 64 digits of the quotient in one step for everybody else. bn >= 2.
(define (%divide-simply! q i a j an b k bn)
  (let loop ((m (%- an bn)))
    (if (%< 0 m)
        (let* ((n (if (%< 64 m) 64 m)) (at (%- m n)) (top (%+ j at bn)))
          (%divide-in-place! a (%+ j at) (%+ bn n) b k bn)
          (%copy-digits! q (%+ i at) a top n)
          (%clear-digits! a top n)
          (loop at)))))

;; Sizes, in digits, from which on these are faster than what comes before.
(define %recursive-division-from 50)
(define %inversion-from 4000)           ; where the inverse is used once
(define %repeated-inversion-from 1000)   ; or often

;; inverse: of b, made by %invert, or #f
(define (%divide! q i a j an b k bn inverse)
  (let ((m (%- an bn)))
    (cond ((if (%< m %recursive-division-from) #t (%< bn %recursive-division-from))
           (%divide-simply! q i a j an b k bn))
          ((%< bn m)                    ; bn digits at a time
           (let ((inverse (cond (inverse inverse) ((%< bn %repeated-inversion-from) #f) (else (%invert b k bn)))))
             (let loop ((m m) (n (let ((r (remainder m bn))) (if (eq? r 0) bn r))))
               (if (%< 0 m)
                   (let ((at (%- m n)))
                     (%divide! q (%+ i at) a (%+ j at) (%+ n bn) b k bn inverse)
                     (loop at bn))))))
          ;; Without the last digits of b, the quotient is nearly the same.
          ((%< (%+ m (%shift-right m 2)) bn) (%divide-part! q i m a j b k bn (%- bn m)))
          (inverse
           (if (eq? m bn)
               (%divide-by-inverse! q i a j b k bn inverse)
               (let ((a2 (%make-digits (%* 2 bn))) (q2 (%make-digits bn)))
                 (%copy-digits! a2 0 a j an)
                 (%divide-by-inverse! q2 0 a2 0 b k bn inverse)
                 (%copy-digits! q i q2 0 m)
                 (%copy-digits! a j a2 0 an))))
          ((%< bn %inversion-from)
           ;; Burnikel and Ziegler (1998): half of the digits, and then the others.
           (let ((h (%half m)))
             (%divide-part! q (%+ i h) (%- m h) a (%+ j h) b k bn h)
             (%divide-part! q i h a j b k bn h)))
          (else (%divide! q i a j an b k bn (%invert b k bn))))))

;; Find m digits of a / b, where a has bn + m digits: ignore the last h digits of b, then
;; subtract what we ignored, times the quotient, and correct that if it is too much.
(define (%divide-part! q i m a j b k bn h)
  (let* ((n (%- bn h)) (at (%+ j h))    ; the parts of a and b that we divide
         (carry
          (if (eq? (%compare-digits a (%+ at m) b (%+ k h) n) 0)
              ;; The quotient would be 2^(60 m): take one less.
              (begin
                (%loop (e i (%+ i m)) (%digit-set! q e 1152921504606846975))
                (%clear-digits! a (%+ at m) n)
                (%add-carry! a (%+ at n) (%+ at n m) (%add-digits! a at a at b (%+ k h) n 0))
                (let ((c (%digit-ref a (%+ at n)))) (%digit-set! a (%+ at n) 0) c))
              (begin (%divide! q i a at (%+ n m) b (%+ k h) n #f) 0)))
         (t (%make-digits (%+ m h))))
    (if (%< m h) (%multiply! t 0 b k h q i m) (%multiply! t 0 q i m b k h))
    (let correct ((rest (%- carry (%subtract-borrow! a (%+ j m h) (%+ j bn) (%subtract-digits! a j a j t 0 (%+ m h) 0)))))
      (if (%< rest 0)
          (begin
            (%subtract-borrow! q i (%+ i m) 1)
            (correct (%+ rest (%add-digits! a j a j b k bn 0))))))))

;;; ---------------------------------------------------------------- Division by multiplication

;; An approximation of 2^(120 n) / b, at most 3 too large or too small, of n + 1 digits. From
;; one, v, of half the precision, a step of Newton's method makes v + v (1 - b v).
(define (%invert b k n)
  (if (%< n (%* 2 %recursive-division-from))
      (let ((a (%make-digits (%+ n n 1))) (q (%make-digits (%+ n 1))))
        (%loop (e 0 (%+ n n)) (%digit-set! a e 1152921504606846975))
        (%divide! q 0 a 0 (%+ n n 1) b k n #f)
        q)
      (let* ((h (%+ (%half (%+ n 1)) 1)) (l (%- n h)) (v (%invert b (%+ k l) h))
             (p (%make-digits (%+ n h 1))) (r (%make-digits (%+ n 1))))
        ;; The error: p = b v - 2^(60 (n + h)), small, positive or not
        (%multiply! p 0 b k n v 0 (%+ h 1))
        (let ((negative? (eq? (%digit-ref p (%+ n h)) 0)))
          (if negative? (%negate-digits! p 0 (%+ n h)))
          ;; Its digits from h - 1 on matter; there are l + 2.
          (let* ((m (%+ l 2)) (t (%make-digits (%+ h 1 m))))
            (%multiply! t 0 v 0 (%+ h 1) p (%- h 1) m)
            (%copy-digits! r l v 0 (%+ h 1))
            (if negative?
                (%add-carry! r m (%+ n 1) (%add-digits! r 0 r 0 t (%+ h 1) m 0))
                (%subtract-borrow! r m (%+ n 1) (%subtract-digits! r 0 r 0 t (%+ h 1) m 0)))
            r)))))

(define (%negate-digits! r i n)         ; r = 2^(60 n) - r
  (let loop ((e 0) (borrow 0))
    (if (%< e n)
        (let ((s (%- (%- 0 (%digit-ref r (%+ i e))) borrow)))
          (%digit-set! r (%+ i e) (%digit-of s))
          (loop (%+ e 1) (%carry s))))))

;; Divide 2 n digits by n digits, given the inverse of b.
(define (%divide-by-inverse! q i a j b k n inverse)
  (let ((t (%make-digits (%+ n n 2))))
    (%multiply! t 0 a (%+ j n -1) (%+ n 1) inverse 0 (%+ n 1))
    (if (eq? (%digit-ref t (%+ n n 1)) 0)
        (%copy-digits! q i t (%+ n 1) n)
        (%loop (e i (%+ i n)) (%digit-set! q e 1152921504606846975)))
    ;; What remains is small, so its last n + 1 digits are enough to know it.
    (%multiply! t 0 q i n b k n)
    (let correct ((top (%- (%- (%digit-ref a (%+ j n)) (%digit-ref t n)) (%subtract-digits! a j a j t 0 n 0))))
      (let ((top (%digit-of top)))
        (cond ((%< 576460752303423487 top) ; negative
               (%subtract-borrow! q i (%+ i n) 1)
               (correct (%+ top (%add-digits! a j a j b k n 0))))
              ((if (eq? top 0) (%< (%compare-digits a j b k n) 0) #f))
              (else
               (%add-carry! q i (%+ i n) 1)
               (correct (%- top (%subtract-digits! a j a j b k n 0)))))))
    (%clear-digits! a (%+ j n) n)))
