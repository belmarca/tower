;;; digit-transforms.scm -- products of large integers by number-theoretic transforms.
;;;
;;; Large products are computed like the products of polynomials: evaluate both factors at many points, multiply the values,
;;; and find the polynomial with these values. If the points are roots of unity, both ways take n log n steps. We compute
;;; modulo three primes just below 2^58, so everything is exact: a coefficient of the product, a sum of up to 2^50 products
;;; of digits, is less than the product of the primes, and is found from its three remainders.
;;;
;;; In terms of polynomials, evaluating is taking remainders: from the remainder by x^2m - s^2 to those by x^m - s and x^m + s,
;;; again and again until m is 1. The numbers s are the same for all sizes: the block number b (from 0) of a level is
;;; split by the root %roots has at b, and becomes the blocks 2b and 2b + 1.
;;;
;;; The inner loops are low-level procedures (docs/LOWLEVEL.md), and the numbers they work on are words, not digits, in objects
;;; that look like large integers. To multiply x by a known w, we keep w' = floor(w 2^64 / p), too. Then w x - q p, with q the
;;; high word of w' x, is the product modulo p, and less than 2p, for every word x (Shoup). Nobody needs numbers below p until
;;; the end (Harvey, "Faster arithmetic for number-theoretic transforms", 2014), and there is room for 64 p in a word: so
;;; hardly anything has to be reduced on the way.

(define-macro (%times w w* p x)         ; x: a variable
  `(- (* ,w ,x) (* ,p (high-word (wide* ,w* ,x)))))
(define-macro (%below x limit)          ; x or x - limit. x: a variable
  `(if (unsigned< ,x ,limit) ,x (- ,x ,limit)))

;; Each prime p is 1 modulo 2^40. With it goes a root of unity of order 2^40.
(define %primes '#((288210584942411777 . 161870554521990380) (288167703988928513 . 238672398188704427) (288166604477300737 . 106958976081006570)))

(define-primitive (%shoup (w word) (p word)) word ; floor(w 2^64 / p), w < p
  (quotient (shift-left (word->wide w) 64) p))

;; The roots found so far, for each prime: w w' w w'... The one at 2^k + n, n < 2^k, is
;; that at 2^k, of order 2^(k+2), times that at n.
(define %roots '#(#f #f #f))

(define-primitive (%put-root! (roots value) (at value) (w value) (p value)) void
  (let ((place (+ (%digit-place roots at) (value->word at))) (w (fixnum->word w)))
    (store! place w)
    (store! (+ place 8) (%shoup w (fixnum->word p)))))
;; Those from k + from to k + to
(define-primitive (%put-roots! (roots value) (k value) (from value) (to value) (w value) (p value)) void
  (let* ((roots (%digit-place roots (word->value 0))) (w (fixnum->word w)) (p (fixnum->word p)) (w* (%shoup w p)))
    (for (e (* 2 (value->word from)) (* 2 (value->word to)) 16)
      (let* ((x (load (+ roots e))) (y (%times w w* p x)) (y (%below y p)) (place (+ roots (+ (* 2 (value->word k)) e))))
        (store! place y)
        (store! (+ place 8) (%shoup y p))))))
(define-primitive (%multiply-modulo (a value) (b value) (p value)) value
  (let* ((a (fixnum->word a)) (b (fixnum->word b)) (p (fixnum->word p)) (y (%times a (%shoup a p) p b)))
    (word->fixnum (%below y p))))

(define-macro (%in-portions names size call) ; for (from to end): call for a part of 0..end at a time
  (let ((from (car names)) (to (cadr names)) (end (caddr names)) (loop (gensym)))
    `(let ,loop ((,from 0))
       (if (%< ,from ,end)
           (let ((,to (if (%< (%- ,end ,from) ,size) ,end (%+ ,from ,size)))) ,call (,loop ,to))))))

(define (%make-roots n prime)           ; n: a power of 2
  (let ((p (car prime)) (roots (%new-digits (%* 2 n))))
    (define (fill! k w)                 ; w has order 4 k
      (if (%< 1 k) (fill! (%half k) (%multiply-modulo w w p)))
      (if (%< k n) (%in-portions (from to k) 256 (%put-roots! roots k from to w p))))
    (%put-root! roots 0 1 p)
    (fill! 274877906944 (cdr prime))    ; 2^38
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

;; The first and second level of splitting at once, for the blocks b to end, of size 4 q, the first of which starts at x[i]; in
;; each quarter only the numbers from `from' to `to'. Results are less than the arguments, plus 4p. In %split-large!, arguments below 64p
;; are first brought below 32p: so 6 levels can follow, whatever came before.
(define-macro (%define-split name x01)
  `(define-primitive (,name (x value) (i value) (q value) (b value) (end value) (roots value) (p value) (from value) (to value)) void
     (let* ((p (fixnum->word p)) (pp (* 2 p)) (q (value->word q)) (roots (%digit-place roots (word->value 0))))
       (let block ((b (fixnum->word b)) (at (%digit-place x i)))
         (if (< b (fixnum->word end))
             (let* ((r (+ roots (* b 16))) (w (load r)) (w* (load (+ r 8)))
                    (r (+ roots (* b 32))) (u (load r)) (u* (load (+ r 8))) (v (load (+ r 16))) (v* (load (+ r 24)))
                    (at1 (+ at q)) (at2 (+ at1 q)) (at3 (+ at2 q)))
               (for (e (value->word from) (value->word to) 8)
                 (let* ((x0 (load (+ at e))) (x1 (load (+ at1 e))) (x2 (load (+ at2 e))) (x3 (load (+ at3 e)))
                        (x0 (,x01 x0 (* 32 p))) (x1 (,x01 x1 (* 32 p)))
                        (x2 (%times w w* p x2)) (x3 (%times w w* p x3))
                        (y0 (+ x0 x2)) (y1 (+ x1 x3)) (y2 (+ (- x0 x2) pp)) (y3 (+ (- x1 x3) pp))
                        (y1 (%times u u* p y1)) (y3 (%times v v* p y3)))
                   (store! (+ at e) (+ y0 y1))
                   (store! (+ at1 e) (+ (- y0 y1) pp))
                   (store! (+ at2 e) (+ y2 y3))
                   (store! (+ at3 e) (+ (- y2 y3) pp))))
               (block (+ b 1) (+ at3 q))))))))
(define-macro (%as-it-is x limit) x)
(%define-split %split-blocks! %as-it-is)
(%define-split %split-large! %below)

(define-primitive (%split-pairs! (x value) (i value) (b value) (end value) (roots value) (p value)) void
  (let* ((p (fixnum->word p)) (roots (%digit-place roots (word->value 0))))
    (let loop ((b (fixnum->word b)) (at (%digit-place x i)))
      (if (< b (fixnum->word end))
          (let* ((r (+ roots (* b 16))) (w (load r)) (w* (load (+ r 8))) (x0 (load at)) (x1 (load (+ at 8))) (x1 (%times w w* p x1)))
            (store! at (+ x0 x1))
            (store! (+ at 8) (+ (- x0 x1) (* 2 p)))
            (loop (+ b 1) (+ at 16)))))))

(define %cache-size 2048)               ; what fits in the fastest memory, in digits

;; The transform of block b, of size m, a power of 2. Numbers may be up to 7p before, and 59p after it.
(define (%transform! x i m b roots p)
  (cond ((%< %cache-size m)
         (let ((q (%shift-right m 2)))
           (%in-portions (from to q) 512 (%split-large! x i q b (%+ b 1) roots p from to))
           (%loop (e 0 4) (%transform! x (%+ i (%* e q)) q (%+ (%* 4 b) e) roots p))))
        (else
         (let level ((m m) (b b) (count 1))
           (cond ((%< 2 m)
                  (let ((q (%shift-right m 2))) (%split-blocks! x i q b (%+ b count) roots p 0 q))
                  (level (%shift-right m 2) (%* 4 b) (%* 4 count)))
                 ((eq? m 2) (%split-pairs! x i b (%+ b count) roots p)))))))

;; (%let-inverse-root (w w* b) roots p body): one over the root at b is minus that at the
;; mirrored place among those of its order. And (p - w)' is 2^64 - 1 - w'.
(define-primitive (%mirrored (b word)) word ; 2^k + n -> 2^k + (2^k - 1 - n)
  (- (- (* 3 (shift-left 1 (- 63 (count-leading-zeros b)))) 1) b))
(define-macro (%let-inverse-root names roots p body)
  (let ((w (car names)) (w* (cadr names)) (b (caddr names)) (at (gensym)))
    `(let* ((,at (+ ,roots (* 16 (if (= ,b 0) 0 (%mirrored ,b)))))
            (,w (if (= ,b 0) 1 (- ,p (load ,at))))
            (,w* (if (= ,b 0) (load (+ ,at 8)) (bitwise-xor -1 (load (+ ,at 8))))))
       ,body)))

;; The way back: everything ends up multiplied by m. Values are below 4p, before and after.
(define-primitive (%join-blocks! (x value) (i value) (q value) (b value) (end value) (roots value) (p value) (from value) (to value)) void
  (let* ((p (fixnum->word p)) (p2 (* 2 p)) (p4 (* 4 p)) (p8 (* 8 p)) (q (value->word q)) (roots (%digit-place roots (word->value 0))))
    (let block ((b (fixnum->word b)) (at (%digit-place x i)))
      (if (< b (fixnum->word end))
          (let ((b0 (* 2 b)) (b1 (+ (* 2 b) 1)))
            (%let-inverse-root (w w* b) roots p
              (%let-inverse-root (u u* b0) roots p
                (%let-inverse-root (v v* b1) roots p
                  (let* ((at1 (+ at q)) (at2 (+ at1 q)) (at3 (+ at2 q)))
                    (for (e (value->word from) (value->word to) 8)
                      (let* ((x0 (load (+ at e))) (x1 (load (+ at1 e))) (x2 (load (+ at2 e))) (x3 (load (+ at3 e)))
                             (y0 (+ x0 x1)) (y1 (+ (- x0 x1) p4)) (y1 (%times u u* p y1))
                             (y2 (+ x2 x3)) (y3 (+ (- x2 x3) p4)) (y3 (%times v v* p y3))
                             (z0 (+ y0 y2)) (z0 (%below z0 p8)) (z2 (+ (- y0 y2) p8)) (z3 (+ (- y1 y3) p2)))
                        (store! (+ at e) (%below z0 p4))
                        (store! (+ at1 e) (+ y1 y3))
                        (store! (+ at2 e) (%times w w* p z2))
                        (store! (+ at3 e) (%times w w* p z3))))
                    (block (+ b 1) (+ at3 q)))))))))))

(define-primitive (%join-pairs! (x value) (i value) (b value) (end value) (roots value) (p value)) void
  (let* ((p (fixnum->word p)) (p4 (* 4 p)) (roots (%digit-place roots (word->value 0))))
    (let loop ((b (fixnum->word b)) (at (%digit-place x i)))
      (if (< b (fixnum->word end))
          (%let-inverse-root (w w* b) roots p
            (let* ((x0 (load at)) (x1 (load (+ at 8))) (s (+ x0 x1)) (d (+ (- x0 x1) p4)))
              (store! at (%below s p4))
              (store! (+ at 8) (%times w w* p d))
              (loop (+ b 1) (+ at 16))))))))

(define (%transform-back! x i m b roots p)
  (cond ((%< %cache-size m)
         (let ((q (%shift-right m 2)))
           (%loop (e 0 4) (%transform-back! x (%+ i (%* e q)) q (%+ (%* 4 b) e) roots p))
           (%in-portions (from to q) 512 (%join-blocks! x i q b (%+ b 1) roots p from to))))
        ((%< 1 m)
         (let ((single? (eq? (%fxand (%digit-bits m) 1) 0))) ; is m an odd power of 2?
           (if single? (%join-pairs! x i (%* (%half m) b) (%* (%half m) (%+ b 1)) roots p))
           (let level ((q (if single? 2 1)))
             (if (%< q m)
                 (let ((count (quotient m (%* 4 q))))
                   (%join-blocks! x i q (%* count b) (%* count (%+ b 1)) roots p 0 q)
                   (level (%* 4 q)))))))))

;; x[at..] = the polynomial with coefficients a, modulo x^m - w and p, where w is root number k. Horner's rule. Below 7p.
(define-primitive (%load-block! (x value) (at value) (m value) (k value) (roots value) (p value) (a value) (j value) (an value) (last value)
                                (from value) (to value)) void
  (let* ((p (fixnum->word p)) (root (+ (%digit-place roots k) (value->word k))) (w (load root)) (w* (load (+ root 8)))
         (x (%digit-place x at)) (a (%digit-place a j)) (m (value->word m)))
    (for (e (value->word from) (value->word to) 8)
      (let* ((start (+ (value->word last) e)) (start (if (< start (value->word an)) start (- start m))))
        (store! (+ x e)
                (if (< start 0) 0
                    (let next ((start (- start m)) (y (unsigned-shift-right (load (+ a start)) 3)))
                      (if (< start 0) y
                          (next (- start m) (+ (%times w w* p y) (unsigned-shift-right (load (+ a start)) 3)))))))))))

;; x = x y scale / 2^64, below 2p: without dividing by p (Montgomery, 1985). 1/p is 2 - p.
(define-primitive (%multiply-values! (x value) (y value) (at value) (scale value) (p value) (from value) (to value)) void
  (let* ((x (%digit-place x at)) (y (%digit-place y at)) (p (fixnum->word p)) (scale (fixnum->word scale)) (scale* (%shoup scale p)))
    (for (e (value->word from) (value->word to) 8)
      (let* ((z (wide* (load (+ x e)) (load (+ y e)))) (q (* (low-word z) (- 2 p))) (t (+ (- (high-word z) (high-word (wide* q p))) p)))
        (store! (+ x e) (%times scale scale* p t))))))

;; 2^64 / n modulo p
(define-primitive (%scale (n value) (p value)) value
  (let* ((p (fixnum->word p)) (c (- 0 (* p (%shoup 1 p)))) (d (- p (quotient p (fixnum->word n)))) (s (%times d (%shoup d p) p c)))
    (word->fixnum (%below s p))))

;; Join the remainders f by x^n - 1 and g by x^h - i, h = n/2: f + (x^n - 1) q, where q = (f - g) / 2 modulo x^h - i, as x^n is -1 there.
(define-primitive (%join-remainders! (x value) (n value) (h value) (roots value) (p value) (from value) (to value)) void
  (let* ((p (fixnum->word p)) (p4 (* 4 p)) (root (+ (%digit-place roots (word->value 0)) 16)) (w (load root)) (w* (load (+ root 8)))
         (x (%digit-place x (word->value 0))) (h (value->word h)) (n (value->word n))
         (halve (unsigned-shift-right (+ p 1) 1)) (halve* (%shoup halve p)))
    (for (e (value->word from) (value->word to) 8)
      (let* ((f0 (load (+ x e))) (f1 (load (+ x (+ h e)))) (g (load (+ x (+ n e)))) (d (+ (- (+ f0 (%times w w* p f1)) g) p4))
             (d (%times halve halve* p d)) (f (+ (- f0 d) (* 2 p))))
        (store! (+ x e) (%below f p4))
        (store! (+ x (+ n e)) d)))))

;; The numbers whose remainders are x1, x2 and x3 (all below 4p) are x1 + p1 (t2 + p2 t3), and the coefficient number e of the result
;; is to be multiplied by 2^(60 e). What is carried goes through two digits of `carry'.
(define-primitive (%combine! (r value) (i value) (x1 value) (x2 value) (x3 value) (carry value) (from value) (to value)) void
  (let* ((r (%digit-place r i)) (x1 (%digit-place x1 (word->value 0))) (x2 (%digit-place x2 (word->value 0)))
         (x3 (%digit-place x3 (word->value 0))) (kept (%digit-place carry (word->value 0)))
         (p1 288210584942411777) (p2 288167703988928513) (p3 288166604477300737)
         (a 59111323895158103) (a* (%shoup a p2))   ; 1/p1 modulo p2
         (b 43980465111040) (b* (%shoup b p3))      ; p1 modulo p3
         (c 86449983060417006) (c* (%shoup c p3)))  ; 1/(p1 p2) modulo p3
    (let loop ((e (value->word from)) (low (load kept)) (high (load (+ kept 8))))
      (if (< e (value->word to))
          (let* ((r1 (load (+ x1 e))) (r1 (%below r1 (* 2 p1))) (r1 (%below r1 p1))
                 (t2 (+ (- (load (+ x2 e)) r1) (* 2 p2))) (t2 (%times a a* p2 t2)) (t2 (%below t2 p2))
                 (t3 (+ (- (- (load (+ x3 e)) r1) (%times b b* p3 t2)) (* 4 p3))) (t3 (%times c c* p3 t3)) (t3 (%below t3 p3))
                 ;; p1 p2 = 576378288931340289 + 72036979270746112 2^60
                 (s (+ (+ (+ (wide* p1 t2) (wide* t3 576378288931340289)) r1) (+ (shift-left (word->wide high) 64) low)))
                 (left (+ (wide* t3 72036979270746112) (unsigned-shift-right s 60))))
            (store! (+ r e) (%stored-digit (* (low-word s) 8)))
            (loop (+ e 8) (low-word left) (high-word left)))
          (begin (store! kept low) (store! (+ kept 8) high))))))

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
           (x3 (%remainders a j an b k bn n more roots 2))
           (carry (%make-digits 2)))
      (%in-portions (from to total) 1024 (%combine! r i x1 x2 x3 carry from to)))))

;; The coefficients of the product modulo one of the primes, below 4p.
(define (%remainders a j an b k bn n more roots which)
  (let* ((p (car (vector-ref %primes which))) (roots (vector-ref roots which)))
    (define (load! x at m root a j an)
      (let ((last (%* m (quotient (%- an 1) m))))
        (%in-portions (from to m) 1024 (%load-block! x at m root roots p a j an last from to))))
    (define (transformed a j an)
      (let ((x (%new-digits (%+ n more))))
        (load! x 0 n 0 a j an)
        (%transform! x 0 n 0 roots p)
        (if (%< 0 more)
            (begin (load! x n more 1 a j an)
                   (%transform! x n more 2 roots p)))
        x))
    (define (multiply! x y at m)
      (let ((scale (%scale m p))) (%in-portions (from to m) 1024 (%multiply-values! x y at scale p from to))))
    (let* ((x (transformed a j an)) (y (if (%same-range? a j an b k bn) x (transformed b k bn))))
      (multiply! x y 0 n)
      (%transform-back! x 0 n 0 roots p)
      (if (%< 0 more)
          (begin (multiply! x y n more)
                 (%transform-back! x n more 2 roots p)
                 (%in-portions (from to more) 1024 (%join-remainders! x n more roots p from to))))
      x)))
