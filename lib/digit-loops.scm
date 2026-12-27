;;; digit-loops.scm -- the inner loops of lib/digits.scm, on untagged words (docs/LOWLEVEL.md).
;;;
;;; Each is one step for the rest of the system: no test for interruptions, no frames, and no space taken. The callers see
;;; to it that none takes longer than some microseconds.
;;;
;;; A digit d, from 0 to 2^60 - 1, is stored as the fixnum it is, that is 8 d. The product of 8 a and 2 b is 16 times that of
;;; the digits: then its high word is the high digit, and nothing has to be shifted from one word to the other.

(define-macro (%digits-header kind n) `(+ (shift-left ,n 16) (+ (* ,kind 256) 13)))

;; Keep the first n digits of x, and set the sign. What is left over becomes an object of its own, as others may walk
;; through the heap. See docs/VALUES.md for the header.
(define-primitive (%finish-digits! (x value) (n value) (negative? value)) value
  (let* ((at (- (value->word x) 2)) (n (fixnum->word n)) (rest (- (unsigned-shift-right (load at) 16) n)))
    (if (< 0 rest) (store! (+ at (* (+ n 1) 8)) (%digits-header 18 (- rest 1))))
    (store! at (%digits-header (if negative? 19 18) n))
    x))

;; Where digit i of x is, or for a number of digits: that many bytes.
(define-primitive (%digit-place (x value) (i value)) word (+ (+ (value->word x) 6) (value->word i)))

(define-macro (%stored-mask) '(shift-left 1152921504606846975 3))
(define-macro (%stored-digit s) `(bitwise-and ,s (%stored-mask)))   ; of a sum of stored digits
(define-macro (%stored-digit-of-16 s) `(bitwise-and (unsigned-shift-right (low-word ,s) 1) -8)) ; of 16 times a sum, in two words

(define-macro (%stored-carry s)         ; of 8 times a sum, what is above the digit
  `(bitwise-or (shift-left (high-word ,s) 4) (bitwise-and (unsigned-shift-right (low-word ,s) 60) 8)))
(define-macro (%doubled x) `(unsigned-shift-right ,x 2)) ; 2 b of 8 b

;;; ---------------------------------------------------------------- Moving, comparing, shifting

(define-primitive (%copy-digits! (r value) (i value) (a value) (j value) (n value)) void
  (copy-bytes! (%digit-place r i) (%digit-place a j) (value->word n)))

(define-primitive (%clear-digits! (r value) (i value) (n value)) void
  (let ((p (%digit-place r i)))
    (for (q p (+ p (value->word n)) 8) (store! q 0))))

;; n without its leading zeros
(define-primitive (%significant (a value) (j value) (n value)) value
  (let ((before (- (%digit-place a j) 8)))
    (let loop ((n (value->word n)))
      (if (and (< 0 n) (= (load (+ before n)) 0)) (loop (- n 8)) (word->value n)))))

(define-macro (%differ a b n) `(bitwise-xor (load (+ ,a ,n)) (load (+ ,b ,n))))
;; -1, 0 or 1. Both have n digits.
(define-primitive (%compare-digits (a value) (j value) (b value) (k value) (n value)) value
  (let ((a (- (%digit-place a j) 8)) (b (- (%digit-place b k) 8)))
    (let loop ((n (value->word n)))
      (cond
        ((and (<= 32 n) (= (bitwise-or (bitwise-or (%differ a b n) (%differ a b (- n 8)))
                                       (bitwise-or (%differ a b (- n 16)) (%differ a b (- n 24)))) 0))
         (loop (- n 32)))
        ((= n 0) (word->fixnum 0))
        (else
          (let ((x (load (+ a n))) (y (load (+ b n))))
            (cond ((= x y) (loop (- n 8))) ((< x y) (word->fixnum -1)) (else (word->fixnum 1)))))))))

;; Length in bits of a digit, or of any fixnum that is not negative.
(define-primitive (%digit-bits (x value)) value
  (word->fixnum (- 61 (count-leading-zeros (bitwise-or (value->word x) 4)))))

(define-primitive (%trailing-zero-bits (x value)) value ; of a fixnum that is not 0
  (word->fixnum (- (count-trailing-zeros (value->word x)) 3)))

;; r = a 2^s, 0 <= s < 60. Returns the digit that comes out. r may be a.
(define-primitive (%shift-up! (r value) (i value) (a value) (j value) (n value) (s value)) value
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (s (fixnum->word s)))
    (let loop ((e 0) (carry 0))
      (if (< e (value->word n))
          (let ((x (load (+ a e))))
            (store! (+ r e) (bitwise-or (%stored-digit (shift-left x s)) carry))
            (loop (+ e 8) (bitwise-and (unsigned-shift-right x (- 60 s)) -8)))
          (word->value carry)))))

;; r = floor(a / 2^s), 0 <= s < 60, where the digit after a is `above'. r may be a,
;; or overlap it if the digits move down.
(define-primitive (%shift-down! (r value) (i value) (a value) (j value) (n value) (s value) (above value)) void
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (s (fixnum->word s)) (last (- (value->word n) 8)))
    (let loop ((e 0) (x (load a)))
      (if (<= e last)
          (let ((next (if (< e last) (load (+ a (+ e 8))) (value->word above))))
            (store! (+ r e) (bitwise-or (bitwise-and (unsigned-shift-right x s) -8) (%stored-digit (shift-left next (- 60 s)))))
            (loop (+ e 8) next))))))

;;; ---------------------------------------------------------------- Addition

;; r = a + b + carry, all of n digits. Returns the carry. r may be a or b.
(define-primitive (%add-digits! (r value) (i value) (a value) (j value) (b value) (k value) (n value) (carry value)) value
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (b (%digit-place b k)))
    (let loop ((e 0) (carry (fixnum->word carry)))
      (if (< e (value->word n))
          (let ((s (+ (+ (load (+ a e)) (load (+ b e))) (* carry 8))))
            (store! (+ r e) (%stored-digit s))
            (loop (+ e 8) (unsigned-shift-right s 63)))
          (word->fixnum carry)))))

;; r = a - b - borrow. Returns what is to be borrowed. r may be a or b.
(define-primitive (%subtract-digits! (r value) (i value) (a value) (j value) (b value) (k value) (n value) (borrow value)) value
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (b (%digit-place b k)))
    (let loop ((e 0) (borrow (- 0 (fixnum->word borrow)))) ; 0 or -1
      (if (< e (value->word n))
          (let ((s (+ (- (load (+ a e)) (load (+ b e))) (* borrow 8))))
            (store! (+ r e) (%stored-digit s))
            (loop (+ e 8) (shift-right s 63)))
          (word->fixnum (- 0 borrow))))))

;; Add carry, a digit, to r[i, end); or subtract it. Returns what is left to do beyond.
(define-primitive (%add-carry! (r value) (i value) (end value) (carry value)) value
  (let ((end (%digit-place r end)))
    (let loop ((p (%digit-place r i)) (carry (value->word carry)))
      (if (and (not (= carry 0)) (< p end))
          (let ((s (+ (load p) carry)))
            (store! p (%stored-digit s))
            (loop (+ p 8) (* (unsigned-shift-right s 63) 8)))
          (word->value carry)))))
(define-primitive (%subtract-borrow! (r value) (i value) (end value) (borrow value)) value
  (let ((end (%digit-place r end)))
    (let loop ((p (%digit-place r i)) (borrow (value->word borrow)))
      (if (and (not (= borrow 0)) (< p end))
          (let ((s (- (load p) borrow)))
            (store! p (%stored-digit s))
            (loop (+ p 8) (* (unsigned-shift-right s 63) 8)))
          (word->value borrow)))))

;; r = a + b, where a has at least as many digits. r has one more; returns how many are needed.
(define-primitive (%magnitude-sum! (r value) (a value) (an value) (b value) (bn value)) value
  (let ((carry (%add-digits! r (word->value 0) a (word->value 0) b (word->value 0) bn (word->value 0)))
        (last (%digit-place r an)))
    (%copy-digits! r bn a bn (word->value (- (value->word an) (value->word bn))))
    (store! last 0)
    (%add-carry! r bn (word->value (+ (value->word an) 8)) carry)
    (if (= (load last) 0) an (word->value (+ (value->word an) 8)))))

;; r = |a - b|, where a has at least as many digits, and r as many as that. Returns how many are needed, as a negative
;; number if a < b.
(define-primitive (%magnitude-difference! (r value) (a value) (an value) (b value) (bn value)) value
  (if (and (eq? an bn) (= (value->word (%compare-digits a (word->value 0) b (word->value 0) an)) -8))
      (begin
        (%subtract-digits! r (word->value 0) b (word->value 0) a (word->value 0) an (word->value 0))
        (word->value (- 0 (value->word (%significant r (word->value 0) an)))))
      (let ((borrow (%subtract-digits! r (word->value 0) a (word->value 0) b (word->value 0) bn (word->value 0))))
        (%copy-digits! r bn a bn (word->value (- (value->word an) (value->word bn))))
        (%subtract-borrow! r bn an borrow)
        (%significant r (word->value 0) an))))

(define-primitive (%absolute-word (n value)) word (let ((n (fixnum->word n))) (if (< n 0) (- 0 n) n)))
(define-primitive (%count-from (before word) (n word)) value ; n digits, from the place after `before' on, without leading zeros
  (let loop ((n n)) (if (and (< 0 n) (= (load (+ before n)) 0)) (loop (- n 8)) (word->value n))))

;; The same for a large integer and a fixnum: r = |a| + |n|, or |a| - |n|. r has an + 1 digits. That the absolute value of a
;; fixnum may be 2^60, one more than a digit, does no harm.
(define-primitive (%change-by-fixnum! (r value) (a value) (an value) (n value) (subtract? value)) value
  (let ((r (%digit-place r (word->value 0))) (a (%digit-place a (word->value 0))) (change (* (%absolute-word n) 8))
        (end (value->word an)))
    (if subtract?
        (let loop ((e 0) (borrow change))
          (if (= borrow 0) (copy-bytes! (+ r e) (+ a e) (- end e)))
          (if (and (< e end) (not (= borrow 0)))
              (let ((s (- (load (+ a e)) borrow)))
                (store! (+ r e) (%stored-digit s))
                (loop (+ e 8) (* (unsigned-shift-right s 63) 8)))
              (if (= (load (+ r (- end 8))) 0) (%count-from (- r 8) (- end 8)) an))) ; one digit less, rarely two
        (let loop ((e 0) (carry change))
          (if (= carry 0) (copy-bytes! (+ r e) (+ a e) (- end e)))
          (if (and (< e end) (not (= carry 0)))
              (let ((s (+ (load (+ a e)) carry)))
                (store! (+ r e) (%stored-digit s))
                (loop (+ e 8) (* (unsigned-shift-right s 63) 8)))
              (begin (store! (+ r end) carry) (word->value (+ end carry)))))))) ; 0 or the digit 1, which is 8

(define-primitive (%store-two! (r word) (n word)) void
  (let ((n (if (< n 0) (- 0 n) n)))
    (store! r (%stored-digit (* n 8)))
    (store! (+ r 8) (* (unsigned-shift-right n 60) 8))))
;; r = |a + b| and |a - b| for fixnums, if that is no fixnum: two digits.
(define-primitive (%store-sum! (r value) (a value) (b value)) void
  (%store-two! (%digit-place r (word->value 0)) (+ (fixnum->word a) (fixnum->word b))))
(define-primitive (%store-difference! (r value) (a value) (b value)) void
  (%store-two! (%digit-place r (word->value 0)) (- (fixnum->word a) (fixnum->word b))))

;;; ---------------------------------------------------------------- Multiplication

;; r = |a b| for fixnums, if that is no fixnum. r has three digits; returns how many are needed.
(define-primitive (%store-product! (r value) (a value) (b value)) value
  (let ((p (wide* (%absolute-word a) (%absolute-word b))) (r (%digit-place r (word->value 0))))
    (store! r (%stored-digit (* (low-word p) 8)))
    (store! (+ r 8) (%stored-digit (* (low-word (unsigned-shift-right p 60)) 8)))
    (store! (+ r 16) (* (unsigned-shift-right (high-word p) 56) 8))
    (word->fixnum (+ 2 (unsigned-shift-right (high-word p) 56))))) ; 2^120 is the only one with three

;; r = |a n| for a large integer and a fixnum. r has an + 1 digits; returns how many are needed.
(define-primitive (%multiply-by-fixnum! (r value) (a value) (an value) (n value)) value
  (let ((r (%digit-place r (word->value 0))) (a (%digit-place a (word->value 0))) (m2 (* (%absolute-word n) 2)))
    (let loop ((e 0) (carry 0))
      (if (< e (value->word an))
          (let ((s (+ (wide* (load (+ a e)) m2) (* carry 16))))
            (store! (+ r e) (%stored-digit-of-16 s))
            (loop (+ e 8) (high-word s)))
          (begin (store! (+ r e) (* carry 8)) (if (= carry 0) an (word->value (+ e 8))))))))

;; r = a m + carry. Returns the last carry, a digit. r may be a.
(define-primitive (%multiply-digit! (r value) (i value) (a value) (j value) (n value) (m value) (carry value)) value
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (m2 (%doubled (value->word m))))
    (let loop ((e 0) (carry (fixnum->word carry)))
      (if (< e (value->word n))
          (let ((s (+ (wide* (load (+ a e)) m2) (* carry 16))))
            (store! (+ r e) (%stored-digit-of-16 s))
            (loop (+ e 8) (high-word s)))
          (word->fixnum carry)))))

;; r = r + a m, for the n digits at these places. Returns the carry, stored.
(define-primitive (%add-row! (r word) (a word) (n word) (m word)) word
  (let ((m2 (%doubled m)))
    (let loop ((e 0) (carry 0))
      (if (< e n)
          (let ((s (+ (+ (wide* (load (+ a e)) m2) (* carry 16)) (* (load (+ r e)) 2))))
            (store! (+ r e) (%stored-digit-of-16 s))
            (loop (+ e 8) (high-word s)))
          (* carry 8)))))

;; r = r - a m. Returns what is to be borrowed, stored. The carry of the product and what is to be borrowed are kept apart, so that
;; the processor can work on both at once.
(define-primitive (%subtract-row! (r word) (a word) (n word) (m word)) word
  (let ((m2 (%doubled m)))
    (let loop ((e 0) (carry 0) (borrow 0)) ; borrow: 0 or -8
      (if (< e n)
          (let* ((p (+ (wide* (load (+ a e)) m2) (* carry 16))) (s (+ (- (load (+ r e)) (%stored-digit-of-16 p)) borrow)))
            (store! (+ r e) (%stored-digit s))
            (loop (+ e 8) (high-word p) (* (shift-right s 63) 8)))
          (- (* carry 8) borrow)))))

;; r = r + a (m + m2 2^60), where r has n + 1 digits. Returns the carry, stored. Here the sum is 8 times that of the digits,
;; as the carry may have 61 bits.
(define-primitive (%add-two-rows! (r word) (a word) (n word) (m word) (m2 word)) word
  (let loop ((e 0) (before 0) (carry 0))
    (if (< e n)
        (let* ((x (unsigned-shift-right (load (+ a e)) 3)) (s (+ (+ (+ (wide* x m) (wide* before m2)) (load (+ r e))) carry)))
          (store! (+ r e) (%stored-digit (low-word s)))
          (loop (+ e 8) x (%stored-carry s)))
        (let ((s (+ (+ (wide* before m2) (load (+ r e))) carry)))
          (store! (+ r e) (%stored-digit (low-word s)))
          (%stored-carry s)))))

;; r = r + a b, where b has four digits, and r has n + 3, plus one that is written only: four products for one carry, one
;; load and one store. The carry has less than 63 bits, but 16 times that is more than a word.
(define-primitive (%add-four-rows! (r word) (a word) (n word) (b word)) void
  (let ((b0 (%doubled (load b))) (b1 (%doubled (load (+ b 8)))) (b2 (%doubled (load (+ b 16)))) (b3 (%doubled (load (+ b 24)))))
    (let loop ((e 0) (a1 0) (a2 0) (a3 0) (carry 0))
      (if (< e (+ n 24))
          (let* ((a0 (if (< e n) (load (+ a e)) 0))
                 (s (+ (+ (+ (wide* a0 b0) (wide* a1 b1)) (wide* a2 b2)) (wide* a3 b3)))
                 (s (+ (+ s (* (load (+ r e)) 2)) (shift-left (word->wide carry) 4))))
            (store! (+ r e) (%stored-digit-of-16 s))
            (loop (+ e 8) a0 a1 a2 (high-word s)))
          (store! (+ r e) (* carry 8))))))

(define-primitive (%bytes-of-digits (x value)) word (* 8 (unsigned-shift-right (load (- (value->word x) 2)) 16)))

;; r = a s - b t, for the digits from `from' to `to', where s and t are less than 2^56: - b is the complement of b, plus 1; so the first
;; carry is t. Returns the carry. Beyond their ends, a and b are 0.
(define-primitive (%combine-rows! (r value) (a value) (s value) (b value) (t value) (from value) (to value) (carry value)) value
  (let* ((r (%digit-place r (word->value 0))) (an (%bytes-of-digits a)) (bn (%bytes-of-digits b))
         (a (%digit-place a (word->value 0))) (b (%digit-place b (word->value 0))) (s2 (* (fixnum->word s) 2)) (t2 (* (fixnum->word t) 2)))
    (let loop ((e (value->word from)) (carry (fixnum->word carry)))
      (if (< e (value->word to))
          (let* ((x (if (< e an) (load (+ a e)) 0)) (y (bitwise-xor (if (< e bn) (load (+ b e)) 0) (%stored-mask)))
                 (z (+ (+ (wide* x s2) (wide* y t2)) (* carry 16))))
            (store! (+ r e) (%stored-digit-of-16 z))
            (loop (+ e 8) (high-word z)))
          (word->fixnum carry)))))

;; r = a b, an >= bn >= 1. r has an + bn digits.
(define-primitive (%multiply-simply! (r value) (i value) (a value) (j value) (an value) (b value) (k value) (bn value)) void
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (b (%digit-place b k)) (n (value->word an)) (bn (value->word bn)))
    (for (p r (+ r n) 8) (store! p 0))
    (let loop ((e 0))
      (let ((at (+ r e)) (left (- bn e)))
        (cond ((<= 32 left)
               (store! (+ at n) 0) (store! (+ at (+ n 8)) 0) (store! (+ at (+ n 16)) 0)
               (%add-four-rows! at a n (+ b e))
               (loop (+ e 32)))
              ((<= 16 left)
               (store! (+ at n) 0)
               (let ((top (%add-two-rows! at a n (load (+ b e)) (load (+ b (+ e 8)))))) (store! (+ at (+ n 8)) top))
               (loop (+ e 16)))
              ((<= 8 left)
               (let ((top (%add-row! at a n (load (+ b e))))) (store! (+ at n) top))))))))

(define-primitive (%propagate! (p word) (carry word)) void ; it ends before the number does
  (let loop ((p p) (carry carry))
    (if (not (= carry 0))
        (let ((s (+ (load p) (* carry 8))))
          (store! p (%stored-digit s))
          (loop (+ p 8) (unsigned-shift-right s 63))))))
;; r = a a. First the products of two different digits, each once. Then double them and add the squares.
(define-primitive (%square-simply! (r value) (i value) (a value) (j value) (n value)) void
  (let ((r (%digit-place r i)) (a (%digit-place a j)) (n (value->word n)))
    (for (p r (+ r (* 2 n)) 8) (store! p 0))
    (let loop ((e 0))
      (if (< (+ e 8) n)
          (let* ((x (load (+ a e))) (y (load (+ a (+ e 8)))) (at (+ r (+ (+ e e) 8))) (rest (- (- n e) 16))
                 ;; x y, then (x + 2^60 y) times the digits after them
                 (s (+ (wide* x (%doubled y)) (* (load at) 2))) (t (+ (load (+ at 8)) (* (high-word s) 8))))
            (store! at (%stored-digit-of-16 s))
            (store! (+ at 8) (%stored-digit t))
            (%propagate! (+ at 16) (unsigned-shift-right t 63))
            (if (< 0 rest)
                (let ((top (%add-two-rows! (+ at 8) (+ a (+ e 16)) rest x y)))
                  (store! (+ at (+ 16 rest)) (+ (load (+ at (+ 16 rest))) top))))
            (loop (+ e 16)))))
    (let loop ((e 0) (carry 0))
      (if (< e n)
          (let* ((x (load (+ a e))) (at (+ r (+ e e))) (s (+ (+ (wide* x (%doubled x)) (shift-left (word->wide (load at)) 2)) (* carry 16)))
                 (t (+ (%doubled (load (+ at 8))) (high-word s)))) ; this is no stored digit, as it may be up to three times as large
            (store! at (%stored-digit-of-16 s))
            (store! (+ at 8) (%stored-digit (* t 8)))
            (loop (+ e 8) (unsigned-shift-right t 60)))))))

;;; ---------------------------------------------------------------- Division

;; floor((2^128 - 1) / d) - 2^64 for a word d whose first bit is set
(define-primitive (%invert-word (d word)) word
  (quotient (+ (shift-left (word->wide (bitwise-xor d -1)) 64) -1) d))

;; Divide u by d, where the quotient fits in a word, given the inverse of d: Möller and Granlund, "Improved division by
;; invariant integers" (2011), algorithm 4. The quotient; the remainder is then u - q d.
(define-primitive (%divide-wide (u wide) (d word) (inverse word)) word
  (let* ((p (+ (wide* inverse (high-word u)) u)) (q (+ (high-word p) 1)) (r (- (low-word u) (* q d)))
         (less? (unsigned< (low-word p) r)) (q (if less? (- q 1) q)) (r (if less? (+ r d) r)))
    (if (unsigned< r d) q (+ q 1))))

;; q = a / |d|, for any fixnum d but 0. Returns the remainder. q may be a.
(define-primitive (%divide-by-digit! (q value) (i value) (a value) (j value) (n value) (d value)) value
  (let* ((q (%digit-place q i)) (a (%digit-place a j)) (d (%absolute-word d)) (s (count-leading-zeros d)) (d (shift-left d s))
         (inverse (%invert-word d)))
    (let loop ((e (- (value->word n) 8)) (r 0)) ; r is the remainder, times 2^s
      (if (< e 0)
          (word->fixnum (unsigned-shift-right r s))
          (let* ((u (+ (shift-left (word->wide r) 60) (shift-left (word->wide (unsigned-shift-right (load (+ a e)) 3)) s)))
                 (y (%divide-wide u d inverse)))
            (store! (+ q e) (* y 8))
            (loop (- e 8) (- (low-word u) (* y d))))))))

;; Only the remainder
(define-primitive (%remainder-by-digit (a value) (n value) (d value)) value
  (let* ((a (%digit-place a (word->value 0))) (d (%absolute-word d)) (s (count-leading-zeros d)) (d (shift-left d s))
         (inverse (%invert-word d)))
    (let loop ((e (- (value->word n) 8)) (r 0))
      (if (< e 0)
          (word->fixnum (unsigned-shift-right r s))
          (let ((u (+ (shift-left (word->wide r) 60) (shift-left (word->wide (unsigned-shift-right (load (+ a e)) 3)) s))))
            (loop (- e 8) (- (low-word u) (* (%divide-wide u d inverse) d))))))))

(define-primitive (%first-digit (x word) (next word) (s word)) word ; x 2^s, with the bits that come in from the next digit
  (bitwise-or (%stored-digit (shift-left x s)) (bitwise-and (unsigned-shift-right next (- 60 s)) -8)))
(define-primitive (%add-back! (a word) (b word) (n word)) void
  (let loop ((e 0) (carry 0))
    (if (< e n)
        (let ((s (+ (+ (load (+ a e)) (load (+ b e))) carry)))
          (store! (+ a e) (%stored-digit s))
          (loop (+ e 8) (* (unsigned-shift-right s 63) 8))))))

;; By hand, a digit of the quotient at a time, dividing a[j, j + an) by b, bn >= 2, where the last digits of a are less
;; than b. The quotient, of an - bn digits, takes the place of the digits after the first bn, which become the remainder.
;; Dividing begins with the first two digits of b, as if both numbers had been shifted so that the highest bit of
;; b is set: only the digits that we look at are.
(define-primitive (%divide-in-place! (a value) (j value) (an value) (b value) (k value) (bn value)) void
  (let* ((a (%digit-place a j)) (b (%digit-place b k)) (n (value->word bn)) (top (+ b (- n 8)))
         (s (- (count-leading-zeros (load top)) 1))
         (b2 (if (< 16 n) (load (- top 16)) 0))
         (d (%first-digit (load top) (load (- top 8)) s)) (d0 (%first-digit (load (- top 8)) b2 s))
         (d4 (shift-left d 1)) (inverse (%invert-word d4)))
    (let loop ((e (- (- (value->word an) n) 8)))
      (if (<= 0 e)
          (let* ((at (+ a e)) (top (+ at n)) (a3 (load top)) (a2 (load (- top 8))) (a1 (load (- top 16)))
                 (a0 (if (< 16 n) (load (- top 24)) 0))
                 (u (%first-digit a3 a2 s)) (u1 (%first-digit a2 a1 s)) (u0 (%first-digit a1 a0 s))
                 (y (if (< u d)
                        (let* ((v (+ (shift-left (word->wide u) 61) (* u1 2))) (y (%divide-wide v d4 inverse)))
                          ;; Look at one more digit: then y is right, or rarely 1 too large.
                          (let correct ((y y) (r (unsigned-shift-right (- (low-word v) (* y d4)) 1)))
                            (let ((p (wide* (* y 2) d0)))
                              (if (if (= (* (high-word p) 8) r) (< u0 (%stored-digit-of-16 p)) (< r (* (high-word p) 8)))
                                  (let ((r (+ r d))) (if (< r 0) (- y 1) (correct (- y 1) r)))
                                  y))))
                        1152921504606846975))
                 (borrow (%subtract-row! at b n (* y 8))))
            (store! top (* (if (< a3 borrow) (begin (%add-back! at b n) (- y 1)) y) 8))
            (loop (- e 8)))))))

;; Make the first k digits of t 0 by adding multiples of m, which is odd and has k digits, two at a time. inverse is -1/m modulo 2^60,
;; and t has room for a carry after 2 k digits. k <= %montgomery-to.
(define-primitive (%clear-by-multiples! (t value) (m value) (k value) (inverse value)) void
  (let* ((t (%digit-place t (word->value 0))) (m (%digit-place m (word->value 0))) (n (value->word k)) (inverse (fixnum->word inverse))
         (m0 (unsigned-shift-right (load m) 3)) (m1 (if (< 8 n) (unsigned-shift-right (load (+ m 8)) 3) 0)))
    (let loop ((e 0))
      (if (< e n)
          (let* ((at (+ t e)) (x (%stored-digit (* (load at) inverse))))
            (if (= (+ e 8) n)
                (%propagate! (+ at n) (unsigned-shift-right (%add-row! at m n x) 3))
                ;; What x m adds to the next digit
                (let* ((next (+ (+ (load (+ at 8)) (* x m1)) (low-word (unsigned-shift-right (+ (wide* x m0) (load at)) 60))))
                       (y (%stored-digit (* next inverse))))
                  (%propagate! (+ at (+ n 8)) (unsigned-shift-right (%add-two-rows! at m n x y) 3))
                  (loop (+ e 16)))))))))

;;; ---------------------------------------------------------------- Divisors and roots of small numbers

;; The greatest common divisor of two digits, by subtractions and shifts: J. Stein, "Computational problems associated with
;; Racah algebra" (1967); Knuth, The Art of Computer Programming, 4.5.2, algorithm B.
(define-primitive (%digit-gcd (a value) (b value)) value
  (let ((a (fixnum->word a)) (b (fixnum->word b)))
    (cond ((= a 0) (word->fixnum b))
          ((= b 0) (word->fixnum a))
          (else
           (let loop ((x (shift-right a (count-trailing-zeros a))) (y (shift-right b (count-trailing-zeros b)))) ; both are odd
             (if (= x y)
                 (word->fixnum (shift-left x (count-trailing-zeros (bitwise-or a b))))
                 (let* ((d (- x y)) (sign (shift-right d 63))) ; go on with the smaller one and |d|, without a jump that nobody can predict
                   (loop (+ y (bitwise-and d sign)) (shift-right (- (bitwise-xor d sign) sign) (count-trailing-zeros d))))))))))

;; floor(sqrt(n)) for an integer of two digits. The root of the nearest flonum has 52 right bits, and a step of
;; Newton's method doubles that.
(define-primitive (%root-of-two (n value)) value
  (let* ((p (%digit-place n (word->value 0))) (low (unsigned-shift-right (load p) 3)) (high (unsigned-shift-right (load (+ p 8)) 3))
         (n (+ (shift-left (word->wide high) 60) low))
         (s (double->word (flsqrt (+ (* (word->double high) 1152921504606846976.) (word->double low)))))
         (s (unsigned-shift-right (+ s (quotient n s)) 1)))
    (let correct ((s s))
      (cond ((< n (wide* s s)) (correct (- s 1)))
            ((< n (wide* (+ s 1) (+ s 1))) (word->fixnum s))
            (else (correct (+ s 1)))))))

;;; ---------------------------------------------------------------- Decimal text

(define-primitive (%put-decimals! (end word) (n word)) void ; before address `end'
  (let loop ((p (- end 2)) (n n))
    (if (< 9 n)
        (let* ((q (quotient n 100)) (r (- n (* q 100))) (tens (quotient r 10)))
          (store-byte! p (+ tens 48))
          (store-byte! (+ p 1) (+ (- r (* tens 10)) 48))
          (loop (- p 2) q))
        (if (< 0 n) (store-byte! (+ p 1) (+ n 48))))))
;; Write the number x, of n digits, so that it ends before index `end' of s, which is full of zeros: 18 characters at a time. x is used up.
(define-primitive (%digits->decimals! (s value) (end value) (x value) (n value)) void
  (let ((s (string-object-bytes s)))
    (let loop ((n n) (end (fixnum->word end)))
      (if (< 0 (value->word n))
          (let ((chunk (%divide-by-digit! x (word->value 0) x (word->value 0) n (word->fixnum 1000000000000000000))))
            (%put-decimals! (+ s end) (fixnum->word chunk))
            (loop (%significant x (word->value 0) n) (- end 18)))))))

;; r = the number written in s from start to end, all of which are decimal digits. r has a digit for each 18 of them. Returns
;; how many are needed.
(define-primitive (%decimals->digits! (r value) (s value) (start value) (end value)) value
  (let* ((s (string-object-bytes s)) (end (+ s (fixnum->word end))))
    (let loop ((p (+ s (fixnum->word start))) (n (word->value 0)))
      (if (= p end)
          n
          (let* ((left (remainder (- end p) 18)) (next (+ p (if (= left 0) 18 left)))
                 (chunk (let read ((p p) (x 0)) (if (< p next) (read (+ p 1) (+ (* x 10) (- (load-byte p) 48))) x)))
                 (carry (%multiply-digit! r (word->value 0) r (word->value 0) n (word->fixnum 1000000000000000000) (word->fixnum chunk))))
            (if (= (value->word carry) 0)
                (loop next n)
                (begin (store! (%digit-place r n) (value->word carry)) (loop next (word->value (+ (value->word n) 8))))))))))
