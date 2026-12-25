;;; utf-8.scm -- characters from and to UTF-8, on words in memory (docs/LOWLEVEL.md).
;;;
;;; What strings.scm calls "characters": a string, one byte for each, or a vector of
;;; them. Both conversions go over their argument twice, first to measure the result and
;;; then to fill it. In between, the argument must not change, or we would write past the
;;; end of the result: so these two want an argument that no other thread can see.

(define-layout (vector-object value 2) (header word) (elements address))

;; The character at address p as 8 * code + number of bytes. A byte that does not start a
;; sequence that is well-formed and complete at `end' is a character of the same number.
(define-primitive (%utf8-at (p word) (end word)) word
  (let* ((b (load-byte p)) (size (if (< b #xE0) 2 (if (< b #xF0) 3 4))) (alone (+ (* b 8) 1)))
    (if (or (< b #xC0) (>= b #xF8) (> (+ p size) end))
        alone
        (let loop ((i 1) (n (bitwise-and b (- (shift-right 128 size) 1))))
          (cond ((< i size)
                 (let ((b (load-byte (+ p i))))
                   (if (= (bitwise-and b #xC0) #x80) (loop (+ i 1) (+ (* n 64) (bitwise-and b #x3F))) alone)))
                ;; Not longer than necessary, not a surrogate, not above the last character.
                ((or (< n (if (= size 2) #x80 (if (= size 3) #x800 #x10000)))
                     (= (shift-right n 11) #x1B) (> n #x10FFFF))
                 alone)
                (else (+ (* n 8) size)))))))

;; Are the bytes of s from start to end all below 128? Eight at a time.
(define-primitive (%ascii-bytes? (s value) (start value) (end value)) value
  (let* ((bytes (string-object-bytes s)) (end (+ bytes (fixnum->word end))) (high (shift-left #x0101010101010101 7)))
    (let loop ((p (+ bytes (fixnum->word start))))
      (cond ((>= p end) #t)
            ((and (= (bitwise-and p 7) 0) (<= (+ p 8) end)) (if (= (bitwise-and (load p) high) 0) (loop (+ p 8)) #f))
            ((< (load-byte p) #x80) (loop (+ p 1)))
            (else #f)))))

;; The number of characters, or if one is above 255, minus this number.
(define-primitive (%utf8-count (s value)) value
  (let* ((p (string-object-bytes s)) (end (+ p (string-object-length s))))
    (let loop ((p p) (n 0) (wide? #f))
      (if (< p end)
          (if (< (load-byte p) #x80)
              (loop (+ p 1) (+ n 1) wide?)
              (let ((c (%utf8-at p end))) (loop (+ p (bitwise-and c 7)) (+ n 1) (if (>= c 2048) #t wide?))))
          (word->fixnum (if (eq? wide? #t) (- 0 n) n))))))

(define-primitive (%utf8-decode! (s value) (chars value) (wide? value)) void
  (let* ((p (string-object-bytes s)) (end (+ p (string-object-length s))))
    (let loop ((p p) (to (if (eq? wide? #t) (vector-object-elements chars) (string-object-bytes chars))))
      (if (< p end)
          (let* ((b (load-byte p)) (c (if (< b #x80) (+ (* b 8) 1) (%utf8-at p end))) (n (shift-right c 3)))
            (if (eq? wide? #t)
                (store! to (+ (shift-left n 8) (value->word #\nul)))
                (store-byte! to n))
            (loop (+ p (bitwise-and c 7)) (+ to (if (eq? wide? #t) 8 1))))))))

(define (%utf8->chars s)
  (let ((n (if (%ascii-bytes? s 0 (string-length s)) (string-length s) (%utf8-count s))))
    (cond ((= n (string-length s)) s)    ; each byte is a character
          ((< n 0) (let ((chars (make-vector (- 0 n) #\nul))) (%utf8-decode! s chars #t) chars))
          (else (let ((chars (make-string n 0))) (%utf8-decode! s chars #f) chars)))))

;;; ---------------------------------------------------------------- The other direction

(define-primitive (%code-at (chars value) (wide? value) (i word)) word
  (if (eq? wide? #t)
      (shift-right (load (+ (vector-object-elements chars) (* i 8))) 8)
      (load-byte (+ (string-object-bytes chars) i))))

(define-primitive (%code-width (n word)) word
  (if (< n #x80) 1 (if (< n #x800) 2 (if (< n #x10000) 3 4))))

(define-primitive (%utf8-length (chars value) (wide? value) (count value)) value
  (let ((count (fixnum->word count)))
    (let loop ((i 0) (n 0))
      (if (< i count) (loop (+ i 1) (+ n (%code-width (%code-at chars wide? i)))) (word->fixnum n)))))

(define-primitive (%utf8-encode! (chars value) (wide? value) (count value) (bytes value)) void
  (let ((count (fixnum->word count)))
    (let next ((i 0) (to (string-object-bytes bytes)))
      (if (< i count)
          (let* ((n (%code-at chars wide? i)) (width (%code-width n)))
            (if (= width 1)
                (store-byte! to n)
                ;; From the last byte to the first, which has as many high ones as there are bytes.
                (let loop ((k (- width 1)) (n n))
                  (if (= k 0)
                      (store-byte! to (+ n (- 256 (shift-right 256 width))))
                      (begin
                        (store-byte! (+ to k) (+ #x80 (bitwise-and n #x3F)))
                        (loop (- k 1) (shift-right n 6))))))
            (next (+ i 1) (+ to width)))))))

(define (%chars->utf8 chars)
  (let* ((wide? (vector? chars)) (count (%chars-length chars))
         (n (if (and (not wide?) (%ascii-bytes? chars 0 count)) count (%utf8-length chars wide? count))))
    (if (and (not wide?) (= n count))
        chars
        (let ((bytes (make-string n 0))) (%utf8-encode! chars wide? count bytes) bytes))))
