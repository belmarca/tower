;;; buffers.scm -- the next character or byte, if the buffer of a port has it, or has room for it.
;;;
;;; Most of what programs read and write one by one does: these low-level procedures (docs/LOWLEVEL.md) take or put
;;; it in one step. If there is more to do they return #f, and have changed nothing: then ports.scm goes on with the
;;; procedures of the core, which know about files, longer buffers and other threads.
;;;
;;; They fetch the buffer from the port once, and look at its size, too, not only at the positions in it. So if two threads
;;; use an input port at the same time without a mutex, characters may be read twice or lost, but no other memory is touched,
;;; even if one of them just puts a longer buffer in place.

(define-layout (input-buffer value 2) (header word) (type value) (name value) (fd value) (bytes value)
  (pos value) (end value) (line value) (line-start value))
(define-layout (output-buffer value 2) (header word) (type value) (name value) (fd value) (bytes value) (fill value))

;; Of a port as in ports.scm. Is p one, textual or not as wanted, and quick, with a core of this type? Then the core,
;; else #f, whatever p is. The types are records, too: %type:port and %type:input-port or %type:output-port.
(define-layout (port-object value 2) (header word) (type value) (core value) (textual? value) (open? value) (quick value))
(define-primitive (%record-of-type? (x value) (type value)) value
  (if (= (bitwise-and (value->word x) 7) 2)
      (if (= (bitwise-and (port-object-header x) #x1F00) #x300) (eq? (port-object-type x) type) #f)
      #f))
(define-primitive (%quick-core (p value) (textual? value) (port-type value) (core-type value)) value
  (if (eq? (%record-of-type? p port-type) #t)
      (let ((core (port-object-quick p)))
        (if (and (eq? (port-object-textual? p) textual?) (eq? (%record-of-type? core core-type) #t)) core #f))
      #f))

;; The value of a key in a dynamic state (lib/dynamic.scm), a list of pairs; or the default.
(define-layout (pair-object value 1) (head value) (tail value))
(define-primitive (%value-in-state (key value) (state value) (default value)) value
  (let loop ((l state))
    (if (= (bitwise-and (value->word l) 7) 1)
        (if (eq? (pair-object-head (pair-object-head l)) key) (pair-object-tail (pair-object-head l)) (loop (pair-object-tail l)))
        default)))

(define-primitive (code->char (n word)) value (word->value (+ (shift-left n 8) (value->word #\nul))))

;;; ---------------------------------------------------------------- Input

;; What is unread in `bytes', the buffer of `in'.
(define-primitive (%unread-start (in value) (bytes value)) word
  (+ (string-object-bytes bytes) (fixnum->word (input-buffer-pos in))))
(define-primitive (%unread-end (in value) (bytes value)) word
  (let* ((end (fixnum->word (input-buffer-end in))) (size (string-object-length bytes)))
    (+ (string-object-bytes bytes) (if (< end size) end size))))

;; Go on behind the next n bytes, the first of which is b; the others are no newlines.
(define-primitive (%pass! (in value) (n word) (b word)) void
  (let ((pos (word->fixnum (+ (fixnum->word (input-buffer-pos in)) n))))
    (set-input-buffer-pos! in pos)
    (if (= b 10)
        (begin
          (set-input-buffer-line! in (word->fixnum (+ (fixnum->word (input-buffer-line in)) 1)))
          (set-input-buffer-line-start! in pos)))))

(define-primitive (%next-byte (in value)) value
  (let* ((bytes (input-buffer-bytes in)) (p (%unread-start in bytes)))
    (if (< p (%unread-end in bytes)) (word->fixnum (load-byte p)) #f)))
(define-primitive (%take-byte! (in value)) value
  (let* ((bytes (input-buffer-bytes in)) (p (%unread-start in bytes)))
    (if (< p (%unread-end in bytes)) (let ((b (load-byte p))) (%pass! in 1 b) (word->fixnum b)) #f)))

;; The next character as 8 * code + number of bytes, as from %utf8-at, or 0. The longest ones have 4 bytes: with
;; fewer in the buffer, one that is not ASCII may go on after the next refill.
(define-primitive (%char-ahead (in value)) word
  (let* ((bytes (input-buffer-bytes in)) (p (%unread-start in bytes)) (end (%unread-end in bytes)))
    (if (< p end)
        (let ((b (load-byte p)))
          (if (< b #x80) (+ (* b 8) 1) (if (<= (+ p 4) end) (%utf8-at p end) 0)))
        0)))
(define-primitive (%next-char (in value)) value
  (let ((c (%char-ahead in))) (if (= c 0) #f (code->char (shift-right c 3)))))
(define-primitive (%take-char! (in value)) value
  (let* ((c (%char-ahead in)) (n (shift-right c 3)))
    (if (= c 0) #f (begin (%pass! in (bitwise-and c 7) n) (code->char n)))))

;; How many bytes at the start of what is unread are at most k whole characters, and all of them, or as many as are
;; certain to be whole?
(define-primitive (%bytes-of-chars (in value) (k value)) value
  (let* ((bytes (input-buffer-bytes in)) (start (%unread-start in bytes)) (end (%unread-end in bytes)))
    (let loop ((p start) (k (fixnum->word k)))
      (if (and (> k 0) (< p end) (or (< (load-byte p) #x80) (<= (+ p 4) end)))
          (loop (if (< (load-byte p) #x80) (+ p 1) (+ p (bitwise-and (%utf8-at p end) 7))) (- k 1))
          (word->fixnum (- p start))))))

;;; ---------------------------------------------------------------- Output

;; Put x behind what is in the buffer: an ASCII character if the port is textual, else a byte. If it is anything
;; else, or there is no room, the result is #f. No other values have these bits.
(define-primitive (%add! (out value) (x value) (textual? value)) value
  (let* ((n (if (eq? textual? #t) (- (value->word x) (value->word #\nul)) (value->word x)))
         (bytes (output-buffer-bytes out)) (fill (fixnum->word (output-buffer-fill out))))
    (if (and (= (bitwise-and n (if (eq? textual? #t) -32513 -2041)) 0) (< fill (string-object-length bytes)))
        (begin
          (store-byte! (+ (string-object-bytes bytes) fill) (shift-right n (if (eq? textual? #t) 8 3)))
          (set-output-buffer-fill! out (word->fixnum (+ fill 1)))
          #t)
        #f)))
