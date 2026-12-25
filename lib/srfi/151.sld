;;; SRFI 151: bitwise operations. Integers of any size are in two's complement, with infinitely many bits.
;;; and, or, xor of two fixnums are a few instructions; the rest is done by lib/integers.scm.

(define-library (srfi 151)
  (export
    bitwise-not bitwise-and bitwise-ior bitwise-xor bitwise-eqv bitwise-nand bitwise-nor
    bitwise-andc1 bitwise-andc2 bitwise-orc1 bitwise-orc2
    arithmetic-shift bit-count integer-length bitwise-if
    bit-set? copy-bit bit-swap any-bit-set? every-bit-set? first-set-bit
    bit-field bit-field-any? bit-field-every? bit-field-clear bit-field-set bit-field-replace bit-field-replace-same
    bit-field-rotate bit-field-reverse
    bits->list list->bits bits->vector vector->bits bits
    bitwise-fold bitwise-for-each bitwise-unfold make-bitwise-generator)
  (import (scheme base) (scheme case-lambda)
          (rename (only (tower core) fixnum? %fxand %fxor %fxxor %exact-and %exact-or %exact-xor
                                     exact:arithmetic-shift exact:integer-length exact:bit-count)
                  (exact:arithmetic-shift arithmetic-shift) (exact:integer-length integer-length) (exact:bit-count bit-count)))
  (begin

    (define (and2 i j) (if (and (fixnum? i) (fixnum? j)) (%fxand i j) (%exact-and i j)))
    (define (or2 i j) (if (and (fixnum? i) (fixnum? j)) (%fxor i j) (%exact-or i j)))
    (define (xor2 i j) (if (and (fixnum? i) (fixnum? j)) (%fxxor i j) (%exact-xor i j)))
    (define (bitwise-not i) (- -1 i))
    (define (eqv2 i j) (bitwise-not (xor2 i j)))
    (define-syntax define-operation         ; of any number of arguments
      (syntax-rules ()
        ((_ name name2 identity)
         (define name
           (case-lambda
             ((i j) (name2 i j))
             (() identity)
             ((i . l) (let loop ((i (name2 i identity)) (l l)) (if (null? l) i (loop (name2 i (car l)) (cdr l))))))))))
    (define-operation bitwise-and and2 -1)
    (define-operation bitwise-ior or2 0)
    (define-operation bitwise-xor xor2 0)
    (define-operation bitwise-eqv eqv2 -1)
    (define (bitwise-nand i j) (bitwise-not (and2 i j)))
    (define (bitwise-nor i j) (bitwise-not (or2 i j)))
    (define (bitwise-andc1 i j) (and2 (bitwise-not i) j))
    (define (bitwise-andc2 i j) (and2 i (bitwise-not j)))
    (define (bitwise-orc1 i j) (or2 (bitwise-not i) j))
    (define (bitwise-orc2 i j) (or2 i (bitwise-not j)))
    (define (bitwise-if mask i j) (or2 (and2 mask i) (and2 (bitwise-not mask) j)))

    ;; ---- Single bits

    (define (bit k) (arithmetic-shift 1 k))
    (define (bit-set? k i) (odd? (arithmetic-shift i (- k))))
    (define (copy-bit k i on?) (if on? (or2 i (bit k)) (and2 i (bitwise-not (bit k)))))
    (define (bit-swap j k i)
      (let ((a (bit-set? j i)) (b (bit-set? k i))) (copy-bit k (copy-bit j i b) a)))
    (define (any-bit-set? test i) (not (= (and2 test i) 0)))
    (define (every-bit-set? test i) (= (and2 test i) test))
    (define (first-set-bit i) (- (integer-length (and2 i (- i))) 1))

    ;; ---- Fields. A mask has ones from start to end.

    (define (mask start end) (arithmetic-shift (- (bit (- end start)) 1) start))
    (define (bit-field i start end) (and2 (arithmetic-shift i (- start)) (mask 0 (- end start))))
    (define (bit-field-any? i start end) (any-bit-set? (mask start end) i))
    (define (bit-field-every? i start end) (every-bit-set? (mask start end) i))
    (define (bit-field-clear i start end) (and2 i (bitwise-not (mask start end))))
    (define (bit-field-set i start end) (or2 i (mask start end)))
    (define (bit-field-replace to from start end) (bit-field-replace-same to (arithmetic-shift from start) start end))
    (define (bit-field-replace-same to from start end) (bitwise-if (mask start end) from to))
    (define (bit-field-rotate i count start end)
      (let ((n (- end start)))
        (if (= n 0)
            i
            (let ((count (modulo count n)) (field (bit-field i start end)))
              (bit-field-replace i (or2 (arithmetic-shift field count) (arithmetic-shift field (- count n))) start end)))))
    (define (bit-field-reverse i start end)
      (bit-field-replace i (list->bits (reverse (bits->list (bit-field i start end) (- end start)))) start end))

    ;; ---- Lists, vectors. Both ways the integer is cut in halves until 48 bits are left, so that a long one takes
    ;; O(n log n) and not O(n^2).

    ;; (f bit acc) for the bits from n - 1 down to 0
    (define (fold-down f acc i n)
      (if (> n 48)
          (let ((half (quotient n 2)))
            (fold-down f (fold-down f acc (arithmetic-shift i (- half)) (- n half)) (bit-field i 0 half) half))
          (let loop ((k (- n 1)) (acc acc)) (if (< k 0) acc (loop (- k 1) (f (bit-set? k i) acc))))))
    ;; and up
    (define (fold-up f acc i n)
      (if (> n 48)
          (let ((half (quotient n 2)))
            (fold-up f (fold-up f acc (bit-field i 0 half) half) (arithmetic-shift i (- half)) (- n half)))
          (let loop ((k 0) (acc acc)) (if (= k n) acc (loop (+ k 1) (f (bit-set? k i) acc))))))
    (define (length-of i options) (if (pair? options) (car options) (integer-length i)))
    (define (bits->list i . options) (fold-down cons '() i (length-of i options)))
    (define (bits->vector i . options)
      (let* ((n (length-of i options)) (v (make-vector n)))
        (fold-up (lambda (on? k) (vector-set! v k on?) (+ k 1)) 0 i n)
        v))
    (define (vector->bits v)
      (let join ((start 0) (end (vector-length v)))
        (if (> (- end start) 48)
            (let ((middle (quotient (+ start end) 2)))
              (or2 (join start middle) (arithmetic-shift (join middle end) (- middle start))))
            (let loop ((k (- end 1)) (i 0))
              (if (< k start) i (loop (- k 1) (+ i i (if (vector-ref v k) 1 0))))))))
    (define (list->bits l) (vector->bits (list->vector l)))
    (define (bits . l) (list->bits l))

    ;; ---- Folds

    (define (bitwise-fold f acc i) (fold-up f acc i (integer-length i)))
    (define (bitwise-for-each f i) (bitwise-fold (lambda (on? acc) (f on?) acc) #t i))
    (define (bitwise-unfold stop? f next seed)
      (let loop ((seed seed) (l '()))
        (if (stop? seed) (list->bits (reverse l)) (loop (next seed) (cons (f seed) l)))))
    (define (make-bitwise-generator i)
      (lambda () (let ((on? (odd? i))) (set! i (arithmetic-shift i -1)) on?)))))
