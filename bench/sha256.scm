;; SHA-256 of n buffers of 64 KiB in a row: 32-bit arithmetic on fixnums, bitwise
;; operations, and reading bytes. Prints the digest as eight decimal numbers.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define buffer-size 65536)

(define round-constants
  '#(#x428a2f98 #x71374491 #xb5c0fbcf #xe9b5dba5 #x3956c25b #x59f111f1
     #x923f82a4 #xab1c5ed5 #xd807aa98 #x12835b01 #x243185be #x550c7dc3
     #x72be5d74 #x80deb1fe #x9bdc06a7 #xc19bf174 #xe49b69c1 #xefbe4786
     #x0fc19dc6 #x240ca1cc #x2de92c6f #x4a7484aa #x5cb0a9dc #x76f988da
     #x983e5152 #xa831c66d #xb00327c8 #xbf597fc7 #xc6e00bf3 #xd5a79147
     #x06ca6351 #x14292967 #x27b70a85 #x2e1b2138 #x4d2c6dfc #x53380d13
     #x650a7354 #x766a0abb #x81c2c92e #x92722c85 #xa2bfe8a1 #xa81a664b
     #xc24b8b70 #xc76c51a3 #xd192e819 #xd6990624 #xf40e3585 #x106aa070
     #x19a4c116 #x1e376c08 #x2748774c #x34b0bcb5 #x391c0cb3 #x4ed8aa4a
     #x5b9cca4f #x682e6ff3 #x748f82ee #x78a5636f #x84c87814 #x8cc70208
     #x90befffa #xa4506ceb #xbef9a3f7 #xc67178f2))

(define (low-32 x) (bitwise-and x #xffffffff))

(define (rotate-right x n)
  (bitwise-or (shift-right x n) (low-32 (shift-left x (- 32 n)))))

;; The four mixing functions of the standard.
(define (big-sigma-0 x) (bitwise-xor (rotate-right x 2) (rotate-right x 13) (rotate-right x 22)))
(define (big-sigma-1 x) (bitwise-xor (rotate-right x 6) (rotate-right x 11) (rotate-right x 25)))
(define (small-sigma-0 x) (bitwise-xor (rotate-right x 7) (rotate-right x 18) (shift-right x 3)))
(define (small-sigma-1 x) (bitwise-xor (rotate-right x 17) (rotate-right x 19) (shift-right x 10)))

(define (choose x y z) (bitwise-xor z (bitwise-and x (bitwise-xor y z))))
(define (majority x y z) (bitwise-or (bitwise-and x y) (bitwise-and z (bitwise-or x y))))

(define (big-endian-32 bytes i)
  (bitwise-or (shift-left (byte-ref bytes i) 24)
              (shift-left (byte-ref bytes (+ i 1)) 16)
              (shift-left (byte-ref bytes (+ i 2)) 8)
              (byte-ref bytes (+ i 3))))

;; Fill the 64 entry message schedule w from the block at `start`.
(define (fill-schedule! w bytes start)
  (do ((i 0 (+ i 1))) ((= i 16))
    (vector-set! w i (big-endian-32 bytes (+ start (* 4 i)))))
  (do ((i 16 (+ i 1))) ((= i 64))
    (vector-set! w i (low-32 (+ (vector-ref w (- i 16))
                                (small-sigma-0 (vector-ref w (- i 15)))
                                (vector-ref w (- i 7))
                                (small-sigma-1 (vector-ref w (- i 2))))))))

(define (add-to-element! v i x)
  (vector-set! v i (low-32 (+ (vector-ref v i) x))))

;; Mix the 64 byte block at `start` into the eight words of `state`.
(define (hash-block! state w bytes start)
  (fill-schedule! w bytes start)
  (let loop ((i 0)
             (a (vector-ref state 0)) (b (vector-ref state 1))
             (c (vector-ref state 2)) (d (vector-ref state 3))
             (e (vector-ref state 4)) (f (vector-ref state 5))
             (g (vector-ref state 6)) (h (vector-ref state 7)))
    (if (< i 64)
        (let ((t1 (+ h (big-sigma-1 e) (choose e f g)
                     (vector-ref round-constants i) (vector-ref w i)))
              (t2 (+ (big-sigma-0 a) (majority a b c))))
          (loop (+ i 1) (low-32 (+ t1 t2)) a b c (low-32 (+ d t1)) e f g))
        (begin
          (add-to-element! state 0 a) (add-to-element! state 1 b)
          (add-to-element! state 2 c) (add-to-element! state 3 d)
          (add-to-element! state 4 e) (add-to-element! state 5 f)
          (add-to-element! state 6 g) (add-to-element! state 7 h)))))

(define (hash-blocks! state w bytes)
  (let ((n (string-length bytes)))
    (do ((start 0 (+ start 64))) ((= start n))
      (hash-block! state w bytes start))))

;; The block that ends a message of `n` bytes, n being a multiple of 64.
(define (final-block n)
  (let ((block (make-string 64 0)))
    (byte-set! block 0 128)
    (do ((i 63 (- i 1))
         (bits (* 8 n) (shift-right bits 8)))
        ((< i 56) block)
      (byte-set! block i (bitwise-and bits 255)))))

(define (test-buffer)
  (let ((bytes (make-string buffer-size 0)))
    (do ((i 0 (+ i 1))) ((= i buffer-size) bytes)
      (byte-set! bytes i (bitwise-and (bitwise-xor i (shift-right i 8)) 255)))))

(define (main n)
  (let ((state (vector #x6a09e667 #xbb67ae85 #x3c6ef372 #xa54ff53a
                       #x510e527f #x9b05688c #x1f83d9ab #x5be0cd19))
        (w (make-vector 64 0))
        (bytes (test-buffer)))
    (do ((i 0 (+ i 1))) ((= i n))
      (hash-blocks! state w bytes))
    (hash-blocks! state w (final-block (* n buffer-size)))
    (do ((i 0 (+ i 1))) ((= i 8))
      (display (vector-ref state i))
      (newline))))

(main (size-argument 1500))
