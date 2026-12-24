;; Printing for the tests, with core forms and primitives only.
;; Everything is built in a buffer and written at once.

(define show-buffer (make-string 65536 0))
(define show-end 0)

(define (show-flush)
  (%write 1 show-buffer 0 show-end)
  (set! show-end 0))

(define (show-byte b)
  (if (= show-end 65536) (show-flush))
  (byte-set! show-buffer show-end b)
  (set! show-end (+ show-end 1)))

(define (show-string s)
  (let loop ((i 0))
    (if (< i (string-length s))
        (begin (show-byte (byte-ref s i)) (loop (+ i 1))))))

;; Works with the negative of n: there is one more negative fixnum.
(define (show-integer n)
  (define (digits n)
    (if (< n -9) (digits (quotient n 10)))
    (show-byte (- 48 (remainder n 10))))
  (if (< n 0) (show-byte 45))
  (digits (if (< n 0) n (- 0 n))))

(define (show-rest x)
  (if (pair? x)
      (begin (show-byte 32) (show-datum (car x)) (show-rest (cdr x)))
      (if (null? x) #f (begin (show-string " . ") (show-datum x)))))

(define (show-datum x)
  (if (fixnum? x) (show-integer x)
  (if (flonum? x)               ; its bits, so that nothing is lost; all NaNs are equal
      (if (= x x)
          (begin (show-string "#fl") (show-integer (flonum-high x)) (show-byte 58) (show-integer (flonum-low x)))
          (show-string "#nan"))
  (if (eq? x #t) (show-string "#t")
  (if (eq? x #f) (show-string "#f")
  (if (null? x) (show-string "()")
  (if (symbol? x) (show-string (symbol-name x))
  (if (string? x) (begin (show-byte 34) (show-string x) (show-byte 34))
  (if (char? x) (begin (show-string "#\\") (show-integer (char->integer x)))
  (if (pair? x) (begin (show-byte 40) (show-datum (car x)) (show-rest (cdr x)) (show-byte 41))
  (if (vector? x)
      (begin
        (show-string "#(")
        (let loop ((i 0))
          (if (< i (vector-length x))
              (begin (if (> i 0) (show-byte 32)) (show-datum (vector-ref x i)) (loop (+ i 1)))))
        (show-byte 41))
  (if (procedure? x) (show-string "#<procedure>")
  (if (record? x) (begin (show-string "#<record ") (show-datum (%record-ref x 0)) (show-byte 62))
  (if (eq? x (void)) (show-string "#<void>")
  (if (eq? x (eof-object)) (show-string "#<eof>")
      (show-string "#<?>"))))))))))))))))

;; (show x ...) prints its arguments on a line.
(define (show . l)
  (let loop ((l l) (first #t))
    (if (pair? l)
        (begin (if first #f (show-byte 32)) (show-datum (car l)) (loop (cdr l) #f))))
  (show-byte 10)
  (show-flush))
