;; Our primitives in terms of Guile's, to compile the programs with guild.
;; Being in a module lets the compiler assume that nothing outside changes the
;; program's definitions. Byte strings become bytevectors.

(define-module (bench program)
  #:use-module (rnrs bytevectors)
  #:use-module (srfi srfi-9)
  #:use-module ((guile) #:hide (make-string string-length substring command-line)))

(define-syntax-rule (byte-ref s i) (bytevector-u8-ref s i))
(define-syntax-rule (byte-set! s i b) (bytevector-u8-set! s i b))
(define-syntax-rule (make-string n b) (make-bytevector n b))
(define-syntax-rule (string-length s) (bytevector-length s))
(define (substring s start end)
  (let ((new (make-bytevector (- end start))))
    (bytevector-copy! s start new 0 (- end start))
    new))

(define-syntax-rule (bitwise-and x ...) (logand x ...))
(define-syntax-rule (bitwise-or x ...) (logior x ...))
(define-syntax-rule (bitwise-xor x ...) (logxor x ...))
(define-syntax-rule (shift-left x n) (ash x n))
(define-syntax-rule (shift-right x n) (ash x (- n)))
(define-syntax-rule (fixnum->flonum x) (exact->inexact x))
(define-syntax-rule (flonum->fixnum x) (inexact->exact (truncate x)))
(define-syntax-rule (flsqrt x) (sqrt x))
(define-syntax-rule (command-line) (cdr ((@ (guile) command-line))))

;; With the default hash function word-count takes minutes on bytevector keys, so
;; hash the bytes here, as our own string-hash does.
(define (hash-bytes s size)
  (let ((n (bytevector-length s)))
    (let loop ((i 0) (h 5381))
      (if (= i n)
          (modulo h size)
          (loop (+ i 1) (logand (+ (* h 33) (bytevector-u8-ref s i)) #xffffffffffff))))))
(define-syntax-rule (make-table) (make-hash-table))
(define-syntax-rule (table-ref t k default) (hashx-ref hash-bytes assoc t k default))
(define-syntax-rule (table-set! t k v) (hashx-set! hash-bytes assoc t k v))

(define-macro (define-record name . fields)
  (let ((symbol (lambda parts
                  (string->symbol (apply string-append (map (lambda (p) (if (symbol? p) (symbol->string p) p)) parts))))))
    `(define-record-type ,name
       (,(symbol "make-" name) ,@fields)
       ,(symbol name "?")
       ,@(map (lambda (f) (list f (symbol name "-" f) (symbol "set-" name "-" f "!"))) fields))))
