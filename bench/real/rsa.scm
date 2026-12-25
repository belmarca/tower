;;; RSA with keys of a size that nobody should use: primes after Miller and Rabin, keys, encryption of texts in blocks,
;;; signatures with a small hash, and two ways to break weak keys. Everything is exact integers.

(import (scheme base) (scheme char) (scheme write) (srfi 1))

;;; ---- Random integers

(define seed 123456789)

(define (random-31!)
  (set! seed (modulo (* seed 48271) 2147483647))
  seed)

(define (random-bits bits)
  (let loop ((left bits) (n 0))
    (if (<= left 0)
        n
        (let ((take (min left 24)))
          (loop (- left take) (+ (* n (expt 2 take)) (quotient (modulo (random-31!) 1073741824) (expt 2 (- 30 take)))))))))

(define (random-below n) (modulo (random-bits (+ 32 (size-in-bits n))) n))

(define (size-in-bits n)
  (let loop ((n n) (bits 0))
    (if (= n 0) bits (loop (quotient n 2) (+ bits 1)))))

;;; ---- Arithmetic modulo n

(define (power-mod base exponent n)
  (let loop ((base (modulo base n)) (exponent exponent) (result 1))
    (cond ((= exponent 0) (modulo result n))
          ((odd? exponent) (loop (modulo (square base) n) (quotient exponent 2) (modulo (* result base) n)))
          (else (loop (modulo (square base) n) (quotient exponent 2) result)))))

;; g, x, y with a x + b y = g = gcd(a, b)
(define (extended-gcd a b)
  (if (= b 0)
      (values a 1 0)
      (let*-values (((q r) (floor/ a b))
                    ((g x y) (extended-gcd b r)))
        (values g y (- x (* q y))))))

(define (inverse-mod a n)
  (let-values (((g x y) (extended-gcd (modulo a n) n)))
    (if (= g 1) (modulo x n) (error "no inverse" a n))))

;;; ---- Primes

(define small-primes
  (let loop ((n 3) (found '(2)))
    (cond ((> n 1000) (reverse found))
          ((any (lambda (p) (= 0 (remainder n p))) found) (loop (+ n 2) found))
          (else (loop (+ n 2) (cons n found))))))

(define (witness? a n)                          ; does a show that n is composite?
  (let halve ((d (- n 1)) (s 0))
    (if (even? d)
        (halve (quotient d 2) (+ s 1))
        (let ((x (power-mod a d n)))
          (and (not (= x 1))
               (let loop ((x x) (k 1))
                 (cond ((= x (- n 1)) #f)
                       ((= k s) #t)
                       (else (loop (modulo (square x) n) (+ k 1))))))))))

(define (prime? n)
  (cond ((< n 2) #f)
        ((memv n small-primes) #t)
        ((any (lambda (p) (= 0 (remainder n p))) small-primes) #f)
        (else
         (let loop ((k 12))
           (or (= k 0)
               (and (not (witness? (+ 2 (random-below (- n 3))) n))
                    (loop (- k 1))))))))

(define (random-prime bits)
  (let* ((top (expt 2 (- bits 1))) (n (+ top (random-bits (- bits 1)))))
    (let loop ((n (if (even? n) (+ n 1) n)))
      (if (prime? n) n (loop (+ n 2))))))

;;; ---- Keys

(define-record-type key (make-key modulus exponent) key? (modulus key-modulus) (exponent key-exponent))

(define public-exponent 65537)

;; Two values: the public and the private key.
(define (make-keys bits)
  (let* ((p (random-prime (quotient bits 2)))
         (q (random-prime (- bits (quotient bits 2))))
         (phi (* (- p 1) (- q 1))))
    (if (or (= p q) (not (= 1 (gcd phi public-exponent))))
        (make-keys bits)
        (values (make-key (* p q) public-exponent)
                (make-key (* p q) (inverse-mod public-exponent phi))))))

(define (apply-key key n) (power-mod n (key-exponent key) (key-modulus key)))

;;; ---- Texts: blocks of bytes become integers

(define (block-size key) (quotient (- (size-in-bits (key-modulus key)) 1) 8))

(define (bytes->integer bytes start end)
  (let loop ((i start) (n 1))                   ; the 1 in front keeps zeros
    (if (= i end) n (loop (+ i 1) (+ (* 256 n) (bytevector-u8-ref bytes i))))))

(define (integer->bytes n)
  (let loop ((n n) (bytes '()))
    (if (= n 1)
        (apply bytevector bytes)
        (loop (quotient n 256) (cons (remainder n 256) bytes)))))

(define (encrypt text key)
  (let* ((bytes (string->utf8 text)) (end (bytevector-length bytes)) (size (- (block-size key) 1)))
    (let loop ((start 0) (blocks '()))
      (if (>= start end)
          (reverse blocks)
          (let ((stop (min end (+ start size))))
            (loop stop (cons (apply-key key (bytes->integer bytes start stop)) blocks)))))))

(define (decrypt blocks key)
  (utf8->string (apply bytevector-append (map (lambda (n) (integer->bytes (apply-key key n))) blocks))))

(define (digest text)
  (let ((sum 7))
    (string-for-each (lambda (c) (set! sum (modulo (+ (* sum 1000003) (char->integer c)) (expt 2 127)))) text)
    sum))

(define (sign text private) (apply-key private (digest text)))
(define (valid? text signature public) (= (digest text) (apply-key public signature)))

;;; ---- Attacks

(define (integer-root n)
  (let-values (((root rest) (exact-integer-sqrt n))) (if (= rest 0) root (+ root 1))))

;; Works if both primes are near each other: a factor, or #f after so many steps.
(define (fermat-factor n steps)
  (let loop ((a (integer-root n)) (k 0))
    (let*-values (((b rest) (exact-integer-sqrt (- (square a) n))))
      (cond ((= rest 0) (- a b))
            ((= k steps) #f)
            (else (loop (+ a 1) (+ k 1)))))))

(define (rho-factor n)
  (let try ((c 1))
    (define (next x) (modulo (+ (square x) c) n))
    (let loop ((slow 2) (fast (next 2)))
      (let ((g (gcd (abs (- slow fast)) n)))
        (cond ((= g 1) (loop (next slow) (next (next fast))))
              ((= g n) (try (+ c 1)))
              (else g))))))

;;; ---- Output

(define (show . things) (for-each display things) (newline))

(define (hexadecimal n)
  (let ((s (string-upcase (number->string n 16))))
    (if (> (string-length s) 40)
        (string-append (string-copy s 0 20) "..." (string-copy s (- (string-length s) 17)))
        s)))

(define message
  "All generalizations are false, including this one. \x3B1;\x3B2;\x3B3; are Greek letters; 0 and 1 are digits. ")

(define (test bits)
  (let*-values (((public private) (make-keys bits)))
    (let* ((text (string-append message message message))
           (blocks (encrypt text public))
           (signature (sign text private)))
      (unless (string=? (decrypt blocks private) text) (error "not the same after decryption" bits))
      (show bits " bits: modulus " (hexadecimal (key-modulus public)) ", " (length blocks) " blocks, the first " (hexadecimal (car blocks)))
      (show "  signature " (hexadecimal signature) ", valid: " (valid? text signature public)
            ", for another text: " (valid? message signature public)))))

(define (next-prime n) (if (prime? n) n (next-prime (+ n 1))))

(define (main)
  (for-each test '(128 256 512 768 1024 1280))
  (let* ((p (random-prime 300)) (q (next-prime (+ p 2 (expt 2 155)))))
    (show "Fermat: " (= p (fermat-factor (* p q) 4000))))
  (let* ((p (random-prime 32)) (q (random-prime 40)) (found (rho-factor (* p q))))
    (show "rho: " (* p q) " = " (min found (quotient (* p q) found)) " * " (max found (quotient (* p q) found))))
  (show "a digest: " (number->string (digest message) 8)))

(main)
