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
;;; index arithmetic wraps, since that needs no test for overflow.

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

;;; ---------------------------------------------------------------- Moving, comparing, shifting

(define (%copy-digits! r i a j n)       ; may overlap if the digits move down
  (%loop (e 0 n) (%digit-set! r (%+ i e) (%digit-ref a (%+ j e)))))

(define (%clear-digits! r i n)
  (%loop (e i (%+ i n)) (%digit-set! r e 0)))

;; n without its leading zeros
(define (%significant a j n)
  (if (if (%< 0 n) (eq? (%digit-ref a (%- (%+ j n) 1)) 0) #f)
      (%significant a j (%- n 1))
      n))

;; -1, 0 or 1. Both have n digits.
(define (%compare-digits a j b k n)
  (if (eq? n 0)
      0
      (let* ((n (%- n 1)) (x (%digit-ref a (%+ j n))) (y (%digit-ref b (%+ k n))))
        (cond ((eq? x y) (%compare-digits a j b k n)) ((%< x y) -1) (else 1)))))

;; Length in bits of a digit. We let the conversion to a flonum find it; it is
;; exact below 2^53.
(define (%digit-bits x)
  (cond ((eq? x 0) 0)
        ((%< x 9007199254740992) (%- (%shift-right (flonum-high (%fixnum->flonum x)) 20) 1022))
        (else (%+ 7 (%digit-bits (%shift-right x 7))))))

;; r = a 2^s, 0 <= s < 60. Returns the digit that comes out. r may be a.
(define (%shift-up! r i a j n s)
  (let ((down (%- 60 s)))
    (let loop ((e 0) (carry 0))
      (if (%< e n)
          (let ((x (%digit-ref a (%+ j e))))
            (%digit-set! r (%+ i e) (%fxor (%digit-of (%shift-left x s)) carry))
            (loop (%+ e 1) (%shift-right x down)))
          carry))))

;; r = floor(a / 2^s), 0 <= s < 60, where the digit after a is `above'. r may be a,
;; or overlap it if the digits move down.
(define (%shift-down! r i a j n s above)
  (let ((up (%- 60 s)) (last (%- n 1)))
    (let loop ((e 0) (x (%digit-ref a j)))
      (if (%< e n)
          (let ((next (if (%< e last) (%digit-ref a (%+ j e 1)) above)))
            (%digit-set! r (%+ i e) (%fxor (%shift-right x s) (%digit-of (%shift-left next up))))
            (loop (%+ e 1) next))))))

;;; ---------------------------------------------------------------- Addition

;; r = a + b + carry, all of n digits. Returns the carry. r may be a or b.
(define (%add-digits! r i a j b k n carry)
  (let loop ((e 0) (carry carry))
    (if (%< e n)
        (let ((s (%+ (%digit-ref a (%+ j e)) (%digit-ref b (%+ k e)) carry)))
          (%digit-set! r (%+ i e) (%digit-of s))
          (loop (%+ e 1) (%carry s)))
        carry)))

;; r = a - b - borrow. Returns what is to be borrowed. r may be a or b.
(define (%subtract-digits! r i a j b k n borrow)
  (let loop ((e 0) (borrow borrow))
    (if (%< e n)
        (let ((s (%- (%- (%digit-ref a (%+ j e)) (%digit-ref b (%+ k e))) borrow)))
          (%digit-set! r (%+ i e) (%digit-of s))
          (loop (%+ e 1) (%carry s)))
        borrow)))

;; Add carry, a digit, to r[i, end); or subtract it. Returns what is left to do beyond.
(define (%add-carry! r i end carry)
  (if (if (eq? carry 0) #f (%< i end))
      (let ((s (%+ (%digit-ref r i) carry)))
        (%digit-set! r i (%digit-of s))
        (%add-carry! r (%+ i 1) end (%carry s)))
      carry))
(define (%subtract-borrow! r i end borrow)
  (if (if (eq? borrow 0) #f (%< i end))
      (let ((s (%- (%digit-ref r i) borrow)))
        (%digit-set! r i (%digit-of s))
        (%subtract-borrow! r (%+ i 1) end (%carry s)))
      borrow))

;;; ---------------------------------------------------------------- Multiplication by digits

;; All products are computed by this: %low-digit and %high-digit are the two parts,
;; in base 2^60, of a b + c d + e + f.

;; r = a m + carry. Returns the last carry, a digit. r may be a.
(define (%multiply-digit! r i a j n m carry)
  (let loop ((e 0) (carry carry))
    (if (%< e n)
        (let ((x (%digit-ref a (%+ j e))))
          (%digit-set! r (%+ i e) (%low-digit x m 0 0 0 carry))
          (loop (%+ e 1) (%high-digit x m 0 0 0 carry)))
        carry)))

;; r = r + a m
(define (%add-product! r i a j n m)
  (let loop ((e 0) (carry 0))
    (if (%< e n)
        (let ((x (%digit-ref a (%+ j e))) (y (%digit-ref r (%+ i e))))
          (%digit-set! r (%+ i e) (%low-digit x m 0 0 y carry))
          (loop (%+ e 1) (%high-digit x m 0 0 y carry)))
        carry)))

;; r = r - a m
(define (%subtract-product! r i a j n m)
  (let loop ((e 0) (carry 0))
    (if (%< e n)
        (let* ((x (%digit-ref a (%+ j e))) (s (%- (%digit-ref r (%+ i e)) (%low-digit x m 0 0 0 carry))))
          (%digit-set! r (%+ i e) (%digit-of s))
          (loop (%+ e 1) (%+ (%high-digit x m 0 0 0 carry) (%carry s))))
        carry)))

;; r = r + a (m + m2 2^60), where r has n + 1 digits. This takes little more time than
;; %add-product!, as each step of the loop, and each carry, is for two products.
(define (%add-two-products! r i a j n m m2)
  (let loop ((e 0) (before 0) (carry 0))
    (let ((y (%digit-ref r (%+ i e))))
      (if (%< e n)
          (let ((x (%digit-ref a (%+ j e))))
            (%digit-set! r (%+ i e) (%low-digit x m before m2 y carry))
            (loop (%+ e 1) x (%high-digit x m before m2 y carry)))
          (begin
            (%digit-set! r (%+ i e) (%low-digit before m2 0 0 y carry))
            (%high-digit before m2 0 0 y carry))))))

;;; ---------------------------------------------------------------- Multiplication

;; Sizes, in digits of the smaller factor, from which on the better algorithm for
;; large numbers is faster: found by tests/numbers/tune.scm.
(define %karatsuba-from 24)
(define %square-karatsuba-from 40)
(define %transform-from 300)
(define %square-transform-from 300)

;; r = a b, an >= bn >= 1. r has an + bn digits.
(define (%multiply! r i a j an b k bn)
  (let ((square? (%same-range? a j an b k bn)))
    (cond ((%< bn (if square? %square-karatsuba-from %karatsuba-from))
           (if square? (%square-simply! r i a j an) (%multiply-simply! r i a j an b k bn)))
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

(define (%multiply-simply! r i a j an b k bn)
  (%clear-digits! r i an)
  (let loop ((e 0))
    (let ((at (%+ i e)))
      (cond ((%< (%+ e 1) bn)
             (%digit-set! r (%+ at an) 0)
             (%digit-set! r (%+ at an 1)
               (%add-two-products! r at a j an (%digit-ref b (%+ k e)) (%digit-ref b (%+ k e 1))))
             (loop (%+ e 2)))
            ((%< e bn)
             (%digit-set! r (%+ at an) (%add-product! r at a j an (%digit-ref b (%+ k e)))))))))

;; First the products of two different digits, each once. Then double them and add
;; the squares.
(define (%square-simply! r i a j n)
  (%clear-digits! r i (%* 2 n))
  (let loop ((e 0))
    (if (%< (%+ e 1) n)
        (let* ((x (%digit-ref a (%+ j e))) (y (%digit-ref a (%+ j e 1))) (at (%+ i e e 1)) (rest (%- (%- n e) 2))
               (old (%digit-ref r at)))
          ;; x y, then (x + 2^60 y) times the digits after them
          (%digit-set! r at (%low-digit x y 0 0 old 0))
          (let ((carry (%add-carry! r (%+ at 1) (%+ at 2) (%high-digit x y 0 0 old 0))))
            (if (%< 0 rest)
                (let ((top (%+ at 1 rest)))
                  (%digit-set! r (%+ top 1) (%+ (%digit-ref r (%+ top 1))
                                                (%add-two-products! r (%+ at 1) a (%+ j e 2) rest x y)))))
            (%add-carry! r (%+ at 2) (%+ i n n) carry))
          (loop (%+ e 2)))))
  (let loop ((e 0) (carry 0))
    (if (%< e n)
        (let* ((x (%digit-ref a (%+ j e))) (at (%+ i e e)) (low (%digit-ref r at)) (high (%digit-ref r (%+ at 1)))
               (middle (%high-digit x x low 2 carry 0)))
          (%digit-set! r at (%low-digit x x low 2 carry 0))
          (%digit-set! r (%+ at 1) (%low-digit high 2 0 0 0 middle))
          (loop (%+ e 1) (%high-digit high 2 0 0 0 middle))))))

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

;;; ---------------------------------------------------------------- Number-theoretic transforms

;; Large products are computed like the products of polynomials: evaluate both
;; factors at many points, multiply the values, and find the polynomial with these
;; values. If the points are roots of unity, both ways take n log n steps. We compute
;; modulo three primes just below 2^58, so everything is exact: a coefficient of the
;; product, a sum of up to 2^50 products of digits, is less than the product of the
;; primes, and is found from its three remainders.
;;
;; In terms of polynomials, evaluating is taking remainders: from the remainder by
;; x^2m - s^2 to those by x^m - s and x^m + s, again and again until m is 1. The
;; numbers s are the same for all sizes: the block number b (from 0) of a level is
;; split by the root %roots has at b, and becomes the blocks 2b and 2b + 1.
;;
;; To multiply x by a known w, we keep w' = floor(w 2^60 / p), too. Then w x - q p, with
;; q the high digit of w' x, is the product modulo p, and less than 2p (Shoup). Nobody
;; needs numbers below p until the end: intermediate values are less than 2^60, and
;; 2p is subtracted from those that are not less than that (Harvey, 2014).

(define-macro (%times w w* p x)         ; x: a variable
  `(%- (%* ,w ,x) (%* ,p (%high-digit ,w* ,x 0 0 0 0))))
(define-macro (%below x limit)          ; x or x - limit, without a jump
  (let ((d (gensym)))
    `(let ((,d (%- ,x ,limit))) (%+ ,d (%fxand (%shift-right ,d 60) ,limit)))))

;; Each prime p is 1 modulo 2^40. With it go a root of unity of order 2^40, and
;; floor(2^117 / p), for divisions by p.
(define %p1 288210584942411777)
(define %p2 288167703988928513)
(define %p3 288166604477300737)
(define %primes
  '#((288210584942411777 161870554521990380 576500337440119050)
     (288167703988928513 238672398188704427 576586123889504806)
     (288166604477300737 106958976081006570 576588323877767779)))

;; floor(w 2^60 / p), given floor(2^117 / p). The estimate is a little too small.
(define (%shoup w p inverse)
  (let* ((q (%fxor (%digit-of (%shift-left (%high-digit w inverse 0 0 0 0) 3))
                   (%shift-right (%low-digit w inverse 0 0 0 0) 57))))
    (let loop ((q q) (r (%- (%shift-left w 60) (%* q p))))
      (if (%< r p) q (loop (%+ q 1) (%- r p))))))

;; The roots found so far, for each prime: w w' w w'... The one at 2^k + n, n < 2^k, is
;; that at 2^k, of order 2^(k+2), times that at n.
(define %roots '#(#f #f #f))

(define (%make-roots n prime)           ; n: a power of 2
  (let ((p (car prime)) (inverse (caddr prime)) (roots (%make-digits (%* 2 n))))
    (define (put! at w)
      (%digit-set! roots (%* 2 at) w)
      (%digit-set! roots (%+ (%* 2 at) 1) (%shoup w p inverse)))
    (define (fill! k w)                 ; w has order 4 k
      (if (%< 1 k) (fill! (%half k) (let ((w* (%shoup w p inverse))) (%below (%times w w* p w) p))))
      (if (%< k n)
          (let ((w* (%shoup w p inverse)))
            (%loop (e 0 k)
              (let ((x (%digit-ref roots (%* 2 e))))
                (put! (%+ k e) (%below (%times w w* p x) p)))))))
    (put! 0 1)
    (fill! 274877906944 (cadr prime))   ; 2^38
    roots))

;; At least n roots for each prime. If two threads make some at the same time, each
;; uses its own, and one is kept.
(define (%find-roots n)
  (let ((roots %roots))
    (if (if (vector-ref roots 0) (%< (%digit-count (vector-ref roots 0)) (%* 2 n)) #t)
        (let ((roots (list->vector (map (lambda (prime) (%make-roots n prime)) (vector->list %primes)))))
          (set! %roots roots)
          roots)
        roots)))

;; The first and second level of splitting at once, for the blocks b to end, of size
;; 4 q, the first of which starts at x[i].
(define (%split-blocks! x i q b end roots p)
  (let ((pp (%* 2 p)))
    (let block ((b b) (i i))
      (if (%< b end)
          (let* ((w (%digit-ref roots (%* 2 b))) (w* (%digit-ref roots (%+ (%* 2 b) 1)))
                 (u (%digit-ref roots (%* 4 b))) (u* (%digit-ref roots (%+ (%* 4 b) 1)))
                 (v (%digit-ref roots (%+ (%* 4 b) 2))) (v* (%digit-ref roots (%+ (%* 4 b) 3)))
                 (i1 (%+ i q)) (i2 (%+ i1 q)) (i3 (%+ i2 q)))
            (%loop (e 0 q)
              (let* ((x0 (%digit-ref x (%+ i e))) (x1 (%digit-ref x (%+ i1 e)))
                     (x2 (%digit-ref x (%+ i2 e))) (x3 (%digit-ref x (%+ i3 e)))
                     (x0 (%below x0 pp)) (x1 (%below x1 pp))
                     (x2 (%times w w* p x2)) (x3 (%times w w* p x3))
                     (y0 (%+ x0 x2)) (y1 (%+ x1 x3)) (y2 (%+ (%- x0 x2) pp)) (y3 (%+ (%- x1 x3) pp))
                     (y0 (%below y0 pp)) (y2 (%below y2 pp))
                     (y1 (%times u u* p y1)) (y3 (%times v v* p y3)))
                (%digit-set! x (%+ i e) (%+ y0 y1))
                (%digit-set! x (%+ i1 e) (%+ (%- y0 y1) pp))
                (%digit-set! x (%+ i2 e) (%+ y2 y3))
                (%digit-set! x (%+ i3 e) (%+ (%- y2 y3) pp))))
            (block (%+ b 1) (%+ i3 q)))))))

(define %cache-size 2048)               ; what fits in the fastest memory, in digits

;; The transform of block b, of size m, a power of 2.
(define (%transform! x i m b roots p)
  (cond ((%< %cache-size m)
         (let ((q (%shift-right m 2)))
           (%split-blocks! x i q b (%+ b 1) roots p)
           (%loop (e 0 4) (%transform! x (%+ i (%* e q)) q (%+ (%* 4 b) e) roots p))))
        (else
         (let level ((m m) (b b) (count 1))
           (cond ((%< 2 m)
                  (%split-blocks! x i (%shift-right m 2) b (%+ b count) roots p)
                  (level (%shift-right m 2) (%* 4 b) (%* 4 count)))
                 ((eq? m 2) (%split-pairs! x i b (%+ b count) roots p)))))))

(define (%split-pairs! x i b end roots p)
  (let ((pp (%* 2 p)))
    (let loop ((b b) (i i))
      (if (%< b end)
          (let* ((w (%digit-ref roots (%* 2 b))) (w* (%digit-ref roots (%+ (%* 2 b) 1)))
                 (x0 (%digit-ref x i)) (x1 (%digit-ref x (%+ i 1)))
                 (x0 (%below x0 pp)) (x1 (%times w w* p x1)))
            (%digit-set! x i (%+ x0 x1))
            (%digit-set! x (%+ i 1) (%+ (%- x0 x1) pp))
            (loop (%+ b 1) (%+ i 2)))))))

;; (%let-inverse-root (w w* b) roots p body): one over the root at b is minus that at the
;; mirrored place among those of its order. And (p - w)' is 2^60 - 1 - w'.
(define-macro (%let-inverse-root names roots p body)
  (let ((w (car names)) (w* (cadr names)) (b (caddr names)) (at (gensym)))
    `(let* ((,at (%* 2 (%mirror ,b)))
            (,w (if (eq? ,b 0) 1 (%- ,p (%digit-ref ,roots ,at))))
            (,w* (if (eq? ,b 0) (%digit-ref ,roots 1) (%- 1152921504606846975 (%digit-ref ,roots (%+ ,at 1))))))
       ,body)))
(define (%mirror b)                     ; 2^k + n -> 2^k + (2^k - 1 - n)
  (if (eq? b 0) 0 (%- (%- (%* 3 (%shift-left 1 (%- (%digit-bits b) 1))) 1) b)))

;; The way back: everything ends up multiplied by m. Values are below 2p, before and after.
(define (%join-blocks! x i q b end roots p)
  (let ((pp (%* 2 p)))
    (let block ((b b) (i i))
      (if (%< b end)
          (%let-inverse-root (w w* b) roots p
            (%let-inverse-root (u u* (%* 2 b)) roots p
              (%let-inverse-root (v v* (%+ (%* 2 b) 1)) roots p
                (let* ((i1 (%+ i q)) (i2 (%+ i1 q)) (i3 (%+ i2 q)))
                  (%loop (e 0 q)
                    (let* ((x0 (%digit-ref x (%+ i e))) (x1 (%digit-ref x (%+ i1 e)))
                           (x2 (%digit-ref x (%+ i2 e))) (x3 (%digit-ref x (%+ i3 e)))
                           (y0 (%below (%+ x0 x1) pp)) (y1 (%+ (%- x0 x1) pp)) (y1 (%times u u* p y1))
                           (y2 (%below (%+ x2 x3) pp)) (y3 (%+ (%- x2 x3) pp)) (y3 (%times v v* p y3))
                           (z2 (%+ (%- y0 y2) pp)) (z3 (%+ (%- y1 y3) pp)))
                      (%digit-set! x (%+ i e) (%below (%+ y0 y2) pp))
                      (%digit-set! x (%+ i1 e) (%below (%+ y1 y3) pp))
                      (%digit-set! x (%+ i2 e) (%times w w* p z2))
                      (%digit-set! x (%+ i3 e) (%times w w* p z3))))
                  (block (%+ b 1) (%+ i3 q))))))))))

(define (%transform-back! x i m b roots p)
  (cond ((%< %cache-size m)
         (let ((q (%shift-right m 2)))
           (%loop (e 0 4) (%transform-back! x (%+ i (%* e q)) q (%+ (%* 4 b) e) roots p))
           (%join-blocks! x i q b (%+ b 1) roots p)))
        ((%< 1 m)
         (let ((single? (eq? (%fxand (%digit-bits m) 1) 0))) ; is m an odd power of 2?
           (if single? (%join-pairs! x i (%* (%half m) b) (%* (%half m) (%+ b 1)) roots p))
           (let level ((q (if single? 2 1)))
             (if (%< q m)
                 (let ((count (quotient m (%* 4 q))))
                   (%join-blocks! x i q (%* count b) (%* count (%+ b 1)) roots p)
                   (level (%* 4 q)))))))))

(define (%join-pairs! x i b end roots p)
  (let ((pp (%* 2 p)))
    (let loop ((b b) (i i))
      (if (%< b end)
          (%let-inverse-root (w w* b) roots p
            (let* ((x0 (%digit-ref x i)) (x1 (%digit-ref x (%+ i 1))) (d (%+ (%- x0 x1) pp)))
              (%digit-set! x i (%below (%+ x0 x1) pp))
              (%digit-set! x (%+ i 1) (%times w w* p d))
              (loop (%+ b 1) (%+ i 2))))))))

;; x[at..] = the polynomial with coefficients a, modulo x^m - w and p. Horner's rule.
(define (%load-block! x at m w w* p a j an)
  (let ((pp (%* 2 p)) (last (%* m (quotient (%- an 1) m))))
    (%loop (e 0 m)
      (%digit-set! x (%+ at e) (if (%< (%+ last e) an) (let ((d (%digit-ref a (%+ j last e)))) (%below d pp)) 0)))
    (let loop ((start (%- last m)))
      (if (%< start 0) #f
          (begin
            (%loop (e 0 m)
              (let ((y (%digit-ref x (%+ at e))) (d (%digit-ref a (%+ j start e))))
                (%digit-set! x (%+ at e) (%+ (%times w w* p y) (%below d pp)))))
            (loop (%- start m)))))))

;; r = a b, by transforms of size n = 2^k. If the product has more digits than that,
;; but at most n + n/2, the polynomial is found from its remainders by x^n - 1 and by
;; x^(n/2) - i, where i^2 = -1: this is block 2 of the second level for size 2n.
(define (%multiply-by-transform! r i a j an b k bn)
  (let* ((total (%+ an bn))
         (n (let loop ((n 8)) (if (%< (%+ n (%half n)) total) (loop (%* 2 n)) n)))
         (more (if (%< n total) (%half n) 0))
         (roots (%find-roots n)))
    (let* ((x1 (%remainders a j an b k bn n more roots 0))
           (x2 (%remainders a j an b k bn n more roots 1))
           (x3 (%remainders a j an b k bn n more roots 2)))
      (%combine! r i total x1 x2 x3))))

;; The coefficients of the product modulo one of the primes.
(define (%remainders a j an b k bn n more roots which)
  (let* ((prime (vector-ref %primes which)) (p (car prime)) (inverse (caddr prime)) (pp (%* 2 p))
         (roots (vector-ref roots which)) (w (%digit-ref roots 2)) (w* (%digit-ref roots 3))
         (transformed
          (lambda (a j an)
            (let ((x (%make-digits (%+ n more))))
              (%load-block! x 0 n 1 (%digit-ref roots 1) p a j an)
              (%transform! x 0 n 0 roots p)
              (if (%< 0 more)
                  (begin (%load-block! x n more w w* p a j an)
                         (%transform! x n more 2 roots p)))
              x)))
         (x (transformed a j an)) (y (if (%same-range? a j an b k bn) x (transformed b k bn)))
         ;; Below, we leave out a division by 2^60 (Montgomery, 1985), and one by the size.
         (scale (let ((c (%+ (%- 1152921504606846975 (%* 4 p)) 1)) (d (%- p (quotient p n)))) ; 2^60 and 1/n
                  (let ((d* (%shoup d p inverse))) (%below (%times d d* p c) p)))))
    (%loop (e 0 (%+ n more))
      (let* ((u (%digit-ref x e)) (v (%digit-ref y e)) (u (%below u pp)) (v (%below v pp))
             ;; Subtract the multiple of p that has the same low digit: 1/p is 2 - p.
             (q (%low-digit (%low-digit u v 0 0 0 0) (%digit-of (%- 2 p)) 0 0 0 0))
             (t (%+ (%- (%high-digit u v 0 0 0 0) (%high-digit q p 0 0 0 0)) p)))
        (%digit-set! x e (%below t pp))))
    (%transform-back! x 0 n 0 roots p)
    (%scale! x 0 n scale p inverse)
    (if (%< 0 more)
        (let ((h more) (halve (%half (%+ p 1))))
          (%transform-back! x n h 2 roots p)
          (%scale! x n h (%below (%* 2 scale) p) p inverse)
          ;; With the remainders f and g: f + (x^n - 1) q, where q = (f - g) / 2 modulo
          ;; x^h - i, as x^n is -1 there.
          (let ((halve* (%shoup halve p inverse)))
            (%loop (e 0 h)
              (let* ((f0 (%digit-ref x e)) (f1 (%digit-ref x (%+ h e))) (g (%digit-ref x (%+ n e)))
                     (d (%+ (%- (%+ f0 (%times w w* p f1)) g) p)) (d (%times halve halve* p d)) (d (%below d p))
                     (f (%+ (%- f0 d) p)))
                (%digit-set! x e (%below f p))
                (%digit-set! x (%+ n e) d))))))
    x))

(define (%scale! x at n c p inverse)    ; the result is below p
  (let ((c* (%shoup c p inverse)))
    (%loop (e at (%+ at n))
      (let* ((y (%digit-ref x e)) (y (%times c c* p y))) (%digit-set! x e (%below y p))))))

;; The numbers whose remainders are x1, x2 and x3 are x1 + p1 (t2 + p2 t3), and the
;; coefficient number e of the result is to be multiplied by 2^(60 e).
(define (%combine! r i total x1 x2 x3)
  (let loop ((e 0) (low 0) (high 0))    ; what is carried: low + high 2^60
    (if (%< e total)
        (let* ((r1 (%digit-ref x1 e)) (r2 (%digit-ref x2 e)) (r3 (%digit-ref x3 e))
               (t2 (%+ (%- r2 r1) (%* 2 %p2)))
               (t2 (%times 59111323895158103 236496718893685313 %p2 t2)) ; 1/p1
               (t2 (%below t2 %p2))
               (t3 (%below (%+ (%- r3 r1) (%* 2 %p3)) (%* 2 %p3)))
               (t3 (%+ (%- t3 (%times 43980465111040 175960792199025 %p3 t2)) (%* 2 %p3))) ; p1
               (t3 (%times 86449983060417006 345876458252481331 %p3 t3)) ; 1/(p1 p2)
               (t3 (%below t3 %p3))
               ;; p1 p2 = 576378288931340289 + 72036979270746112 2^60
               (carry (%high-digit t2 %p1 t3 576378288931340289 r1 low)))
          (%digit-set! r (%+ i e) (%low-digit t2 %p1 t3 576378288931340289 r1 low))
          (loop (%+ e 1)
                (%low-digit t3 72036979270746112 0 0 high carry)
                (%high-digit t3 72036979270746112 0 0 high carry))))))

;;; ---------------------------------------------------------------- Division

;; Divisors must be normalized: their highest bit, of weight 2^59 in the last digit,
;; is set. The callers shift both operands, which does not change the quotient.

;; floor((2^120 - 1) / d) - 2^60 for a normalized digit d: a long division in base
;; 2^30, as our only division is that of fixnums.
(define (%invert-digit d)
  (let ((d1 (%shift-right d 30)) (d0 (%fxand d 1073741823)))
    (define (step u next)               ; the digit q of (u 2^30 + next) / d; u < d
      (let loop ((q (quotient u d1)) (r (remainder u d1)))
        (if (if (%< 1073741823 q) #t (%< (%+ (%shift-left r 30) next) (%* q d0)))
            (let ((r (%+ r d1))) (if (%< 1073741823 r) (%- q 1) (loop (%- q 1) r)))
            q)))
    (let* ((u (%- 1152921504606846975 d)) (q1 (step u 1073741823))
           (rest (%- (%+ (%shift-left u 30) 1073741823) (%* q1 d))))
      (%+ (%shift-left q1 30) (step rest 1073741823)))))

;; (%let-division (q r) (high low d inverse) body): divide the two digits high low by d,
;; where high < d: Möller and Granlund, "Improved division by invariant integers" (2011).
(define-macro (%let-division names operands body)
  (let ((q (car names)) (r (cadr names)) (high (car operands)) (low (cadr operands))
        (d (caddr operands)) (inverse (car (cdddr operands))) (part (gensym)))
    `(let* ((,part (%low-digit ,inverse ,high 0 0 ,low 0))
            (,q (%digit-of (%+ (%high-digit ,inverse ,high 0 0 ,low 0) ,high 1)))
            (,r (%digit-of (%- ,low (%* ,q ,d))))
            (,q (if (%< ,part ,r) (%digit-of (%- ,q 1)) ,q))
            (,r (if (%< ,part ,r) (%digit-of (%+ ,r ,d)) ,r)))
       (let* ((,q (if (%< ,r ,d) ,q (%+ ,q 1))) (,r (if (%< ,r ,d) ,r (%- ,r ,d))))
         ,body))))

;; q = a / d, for any digit d > 0. Returns the remainder. q may be a.
(define (%divide-by-digit! q i a j n d)
  (let* ((s (%- 60 (%digit-bits d))) (down (%- 60 s)) (d (%shift-left d s)) (inverse (%invert-digit d)))
    (let loop ((e (%- n 1)) (x (%digit-ref a (%+ j n -1))) (r (%shift-right (%digit-ref a (%+ j n -1)) down)))
      (let* ((next (if (%< 0 e) (%digit-ref a (%+ j e -1)) 0))
             (low (%fxor (%digit-of (%shift-left x s)) (%shift-right next down))))
        (%let-division (y r) (r low d inverse)
          (begin
            (%digit-set! q (%+ i e) y)
            (if (%< 0 e) (loop (%- e 1) next r) (%shift-right r s))))))))

;; From here on, dividing a by b means: a[j, j + an) must be less than b 2^(60 (an - bn)).
;; The quotient, of an - bn digits, goes to q, and the remainder replaces the first bn
;; digits of a; the others become 0.

;; By hand, a digit of the quotient at a time. bn >= 2.
(define (%divide-simply! q i a j an b k bn)
  (let* ((d (%digit-ref b (%+ k bn -1))) (d0 (%digit-ref b (%+ k bn -2))) (inverse (%invert-digit d)))
    (let loop ((e (%- (%- an bn) 1)))
      (if (%< e 0) #f
          (let* ((at (%+ j e)) (top (%+ at bn)) (u (%digit-ref a top)) (u1 (%digit-ref a (%- top 1)))
                 (u0 (%digit-ref a (%- top 2)))
                 (y (if (%< u d)
                        (%let-division (y r) (u u1 d inverse)
                          ;; Look at one more digit: then y is right, or rarely 1 too large.
                          (let correct ((y y) (r r))
                            (let ((high (%high-digit y d0 0 0 0 0)))
                              (if (if (eq? high r) (%< u0 (%low-digit y d0 0 0 0 0)) (%< r high))
                                  (let ((r (%+ r d))) (if (%< r 0) (%- y 1) (correct (%- y 1) r)))
                                  y))))
                        1152921504606846975))
                 (borrow (%subtract-product! a at b k bn y)))
            (%digit-set! a top 0)
            (%digit-set! q (%+ i e)
              (if (%< u borrow)
                  (begin (%add-digits! a at a at b k bn 0) (%- y 1))
                  y))
            (loop (%- e 1)))))))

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
