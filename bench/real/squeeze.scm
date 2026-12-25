;;; Compression of bytes: LZ77 with chains of earlier places, then a Huffman code for literals and lengths and one for
;;; distances. The result is a bytevector that contains the lengths of the codes; it is unpacked again and compared.

(import (scheme base) (scheme write) (srfi 1) (srfi 132))

;;; ---- Bits, the lowest first

(define-record-type bit-writer (make-bit-writer* bytes size buffer count) bit-writer?
  (bytes writer-bytes set-writer-bytes!)
  (size writer-size set-writer-size!)
  (buffer writer-buffer set-writer-buffer!)
  (count writer-count set-writer-count!))

(define (make-bit-writer) (make-bit-writer* (make-bytevector 1024) 0 0 0))

(define (put-byte! w byte)
  (let ((size (writer-size w)))
    (when (= size (bytevector-length (writer-bytes w)))
      (set-writer-bytes! w (bytevector-append (writer-bytes w) (make-bytevector size))))
    (bytevector-u8-set! (writer-bytes w) size byte)
    (set-writer-size! w (+ size 1))))

(define (put-bits! w value count)
  (let loop ((buffer (+ (writer-buffer w) (* value (expt 2 (writer-count w)))))
             (count (+ (writer-count w) count)))
    (cond ((>= count 8)
           (put-byte! w (remainder buffer 256))
           (loop (quotient buffer 256) (- count 8)))
          (else
           (set-writer-buffer! w buffer)
           (set-writer-count! w count)))))

(define (finish-bits w)
  (when (> (writer-count w) 0) (put-byte! w (writer-buffer w)))
  (bytevector-copy (writer-bytes w) 0 (writer-size w)))

(define-record-type bit-reader (make-bit-reader bytes position buffer count) bit-reader?
  (bytes reader-bytes)
  (position reader-position set-reader-position!)
  (buffer reader-buffer set-reader-buffer!)
  (count reader-count set-reader-count!))

(define (get-bit! r)
  (when (= 0 (reader-count r))
    (set-reader-buffer! r (bytevector-u8-ref (reader-bytes r) (reader-position r)))
    (set-reader-position! r (+ 1 (reader-position r)))
    (set-reader-count! r 8))
  (let ((buffer (reader-buffer r)))
    (set-reader-buffer! r (quotient buffer 2))
    (set-reader-count! r (- (reader-count r) 1))
    (remainder buffer 2)))

(define (get-bits! r count)
  (let loop ((k 0) (place 1) (value 0))
    (if (= k count)
        value
        (loop (+ k 1) (* place 2) (+ value (* place (get-bit! r)))))))

;;; ---- Huffman codes

;; A tree is a symbol (a number), or a pair of trees.
(define (code-lengths frequencies)
  (let ((lengths (make-vector (vector-length frequencies) 0)))
    (define (walk tree depth)
      (cond ((pair? tree) (walk (car tree) (+ depth 1)) (walk (cdr tree) (+ depth 1)))
            (else (vector-set! lengths tree (max 1 depth)))))
    (define (lighter? a b) (< (car a) (car b)))
    (define (insert entry queue)
      (cond ((null? queue) (list entry))
            ((lighter? entry (car queue)) (cons entry queue))
            (else (cons (car queue) (insert entry (cdr queue))))))
    (let ((leaves (filter-map (lambda (symbol)
                                (let ((n (vector-ref frequencies symbol)))
                                  (and (> n 0) (cons n symbol))))
                              (iota (vector-length frequencies)))))
      (let loop ((queue (list-sort lighter? leaves)))
        (cond ((null? queue) #f)
              ((null? (cdr queue)) (walk (cdar queue) 0))
              (else
               (let ((a (car queue)) (b (cadr queue)))
                 (loop (insert (cons (+ (car a) (car b)) (cons (cdr a) (cdr b))) (cddr queue))))))))
    lengths))

;; The canonical code: symbols sorted by length, then by value, get codes that count upwards. Calls (use symbol code length).
(define (assign-codes lengths use)
  (let* ((symbols (filter (lambda (s) (> (vector-ref lengths s) 0)) (iota (vector-length lengths))))
         (sorted (list-sort (lambda (a b)
                              (let ((la (vector-ref lengths a)) (lb (vector-ref lengths b)))
                                (or (< la lb) (and (= la lb) (< a b)))))
                            symbols)))
    (let loop ((symbols sorted) (code 0) (length 0))
      (unless (null? symbols)
        (let* ((s (car symbols)) (l (vector-ref lengths s))
               (code (* code (expt 2 (- l length)))))
          (use s code l)
          (loop (cdr symbols) (+ code 1) l))))))

(define (reverse-bits code length)
  (let loop ((k length) (code code) (result 0))
    (if (= k 0)
        result
        (loop (- k 1) (quotient code 2) (+ (* 2 result) (remainder code 2))))))

;; symbol -> (bits . length), the bits in the order of writing
(define (encoder lengths)
  (let ((table (make-vector (vector-length lengths) #f)))
    (assign-codes lengths (lambda (symbol code length)
                            (vector-set! table symbol (cons (reverse-bits code length) length))))
    (lambda (writer symbol)
      (let ((entry (vector-ref table symbol)))
        (put-bits! writer (car entry) (cdr entry))))))

;; a tree of pairs: left for 0, right for 1
(define (decoder lengths)
  (define (insert tree code length symbol)
    (if (= length 0)
        symbol
        (let ((tree (or tree (cons #f #f))) (half (expt 2 (- length 1))))
          (if (< code half)
              (cons (insert (car tree) code (- length 1) symbol) (cdr tree))
              (cons (car tree) (insert (cdr tree) (- code half) (- length 1) symbol))))))
  (let ((root #f))
    (assign-codes lengths (lambda (symbol code length) (set! root (insert root code length symbol))))
    (lambda (reader)
      (let loop ((tree root))
        (if (pair? tree)
            (loop (if (= 0 (get-bit! reader)) (car tree) (cdr tree)))
            tree)))))

;;; ---- Matches

(define minimum-match 4)
(define maximum-match 100)
(define window 16384)
(define hash-size 4096)

(define (hash-at bytes i)
  (modulo (+ (* 7919 (bytevector-u8-ref bytes i))
             (* 104729 (bytevector-u8-ref bytes (+ i 1)))
             (* 611953 (bytevector-u8-ref bytes (+ i 2)))
             (* 15485863 (bytevector-u8-ref bytes (+ i 3))))
          hash-size))

(define (match-length bytes a b)
  (let ((limit (min maximum-match (- (bytevector-length bytes) b))))
    (let loop ((n 0))
      (if (and (< n limit) (= (bytevector-u8-ref bytes (+ a n)) (bytevector-u8-ref bytes (+ b n))))
          (loop (+ n 1))
          n))))

;; A list of literals (bytes) and matches (pairs of length and distance).
(define (find-matches bytes)
  (let* ((end (bytevector-length bytes))
         (heads (make-vector hash-size -1))
         (previous (make-vector end -1)))
    (define (enter! i)
      (when (<= (+ i minimum-match) end)
        (let ((h (hash-at bytes i)))
          (vector-set! previous i (vector-ref heads h))
          (vector-set! heads h i))))
    ;; two values: the longest match for i, and where it starts
    (define (longest i)
      (if (> (+ i minimum-match) end)
          (values 0 0)
          (let loop ((candidate (vector-ref heads (hash-at bytes i))) (tries 24) (best 0) (where 0))
            (if (or (< candidate 0) (= tries 0) (> (- i candidate) window))
                (values best where)
                (let ((n (match-length bytes candidate i)))
                  (if (> n best)
                      (loop (vector-ref previous candidate) (- tries 1) n candidate)
                      (loop (vector-ref previous candidate) (- tries 1) best where)))))))
    (let loop ((i 0) (tokens '()))
      (if (= i end)
          (reverse tokens)
          (let-values (((n where) (longest i)))
            (if (>= n minimum-match)
                (begin
                  (do ((k i (+ k 1))) ((= k (+ i n))) (enter! k))
                  (loop (+ i n) (cons (cons n (- i where)) tokens)))
                (begin
                  (enter! i)
                  (loop (+ i 1) (cons (bytevector-u8-ref bytes i) tokens)))))))))

;;; ---- The format: the size, the lengths of both codes, the tokens. A match is 256 + its length, then its distance: the
;;; number of bits has a code, the bits follow.

(define literal-codes (+ 257 maximum-match))
(define distance-codes 16)

(define (bit-length n) (if (= n 0) 0 (+ 1 (bit-length (quotient n 2)))))

(define (compress bytes)
  (let ((tokens (find-matches bytes))
        (literals (make-vector literal-codes 0))
        (distances (make-vector distance-codes 0))
        (w (make-bit-writer)))
    (define (count! v i) (vector-set! v i (+ 1 (vector-ref v i))))
    (for-each (lambda (token)
                (cond ((pair? token)
                       (count! literals (+ 256 (car token)))
                       (count! distances (bit-length (cdr token))))
                      (else (count! literals token))))
              tokens)
    (let* ((literal-lengths (code-lengths literals))
           (distance-lengths (code-lengths distances))
           (put-literal! (encoder literal-lengths))
           (put-distance! (encoder distance-lengths)))
      (put-bits! w (bytevector-length bytes) 32)
      (vector-for-each (lambda (l) (put-bits! w l 5)) literal-lengths)
      (vector-for-each (lambda (l) (put-bits! w l 5)) distance-lengths)
      (for-each (lambda (token)
                  (cond ((pair? token)
                         (let ((bits (bit-length (cdr token))))
                           (put-literal! w (+ 256 (car token)))
                           (put-distance! w bits)
                           (put-bits! w (cdr token) bits)))
                        (else (put-literal! w token))))
                tokens)
      (values (finish-bits w) (count pair? tokens) (length tokens)))))

(define (decompress packed)
  (let* ((r (make-bit-reader packed 0 0 0))
         (size (get-bits! r 32))
         (get-lengths (lambda (n)
                        (let ((v (make-vector n)))
                          (do ((i 0 (+ i 1))) ((= i n) v) (vector-set! v i (get-bits! r 5))))))
         (get-literal (decoder (get-lengths literal-codes)))
         (get-distance (decoder (get-lengths distance-codes)))
         (bytes (make-bytevector size)))
    (let loop ((i 0))
      (if (= i size)
          bytes
          (let ((symbol (get-literal r)))
            (if (< symbol 256)
                (begin (bytevector-u8-set! bytes i symbol) (loop (+ i 1)))
                (let* ((n (- symbol 256)) (distance (get-bits! r (get-distance r))))
                  (do ((k 0 (+ k 1))) ((= k n))
                    (bytevector-u8-set! bytes (+ i k) (bytevector-u8-ref bytes (- (+ i k) distance))))
                  (loop (+ i n)))))))))

;;; ---- What to compress

(define seed 5)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define syllables '#("ka" "to" "ri" "mon" "sel" "va" "ne" "ishi" "tor" "ul" "pra" "den"))

(define (make-words n)
  (let ((v (make-vector n)))
    (do ((i 0 (+ i 1))) ((= i n) v)
      (let loop ((k (+ 1 (random 3))) (word ""))
        (if (= k 0)
            (vector-set! v i word)
            (loop (- k 1) (string-append word (vector-ref syllables (random (vector-length syllables))))))))))

;; Words of a small vocabulary; the smaller the number, the more frequent.
(define (make-text words size)
  (let ((out (open-output-string)))
    (let loop ((left size))
      (if (<= left 0)
          (string->utf8 (get-output-string out))
          (let* ((a (random (vector-length words))) (word (vector-ref words (random (+ a 1)))))
            (write-string word out)
            (write-string (case (random 12) ((0) ", ") ((1) ".\n") (else " ")) out)
            (loop (- left (string-length word) 1)))))))

(define (make-noise size)
  (let ((v (make-bytevector size)))
    (do ((i 0 (+ i 1))) ((= i size) v) (bytevector-u8-set! v i (quotient (random 65536) 256)))))

(define (make-picture width height)
  (let ((v (make-bytevector (* width height))))
    (do ((y 0 (+ y 1))) ((= y height) v)
      (do ((x 0 (+ x 1))) ((= x width))
        (bytevector-u8-set! v (+ x (* y width)) (if (< (+ (square (- x 128)) (square (- y 128))) 9000) (quotient (* 3 x) 8) 7))))))

(define (test name bytes)
  (let-values (((packed matches tokens) (compress bytes)))
    (unless (equal? (decompress packed) bytes) (error "not the same after unpacking" name))
    (for-each display (list name ": " (bytevector-length bytes) " -> " (bytevector-length packed) " bytes, " matches " matches in "
                            tokens " tokens"))
    (newline)))

(test "text" (make-text (make-words 600) 1200000))
(test "noise" (make-noise 100000))
(test "picture" (make-picture 256 256))
(test "one letter" (make-bytevector 20000 65))
(test "short" (string->utf8 "abracadabra"))
