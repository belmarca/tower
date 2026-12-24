;; Formats: texts with places for values.
;;
;;   ~a  any value, as by display        ~5d  a number in a field of 5 characters
;;   ~s  as by write                     ~{ ... ~}  once for each element of a list, which
;;   ~%  a new line    ~~  a tilde                  must be the list of the values for the inside
;;
;; (read-format text) makes a list of it, of strings and (display) (write) (number width)
;; (each part ...); (run-format parts value ...) writes to the current output port.

(define (read-format text)
  (define at 0)
  (define (next!)
    (if (= at (string-length text)) (error "format: this ends too early:" text))
    (set! at (+ at 1))
    (string-ref text (- at 1)))
  (define (literal from) (if (= from at) '() (list (substring text from at))))
  (define (directive width inside?)
    (let ((c (next!)))
      (case c
        ((#\a) (cons '(display) (parts inside?)))
        ((#\s) (cons '(write) (parts inside?)))
        ((#\d) (cons (list 'number width) (parts inside?)))
        ((#\%) (cons "\n" (parts inside?)))
        ((#\~) (cons "~" (parts inside?)))
        ((#\{) (let ((body (parts #t))) (cons (cons 'each body) (parts inside?))))
        ((#\}) (if inside? '() (error "format: ~} without ~{:" text)))
        (else
         (if (char-numeric? c)
             (directive (+ (* 10 width) (- (char->integer c) (char->integer #\0))) inside?)
             (error "format: unknown directive in" text))))))
  (define (parts inside?)
    (let ((start at))
      (let loop ()
        (cond ((= at (string-length text))
               (if inside? (error "format: ~{ without ~}:" text))
               (literal start))
              ((char=? (string-ref text at) #\~)
               (let ((before (literal start)))
                 (set! at (+ at 1))
                 (append before (directive 0 inside?))))
              (else (set! at (+ at 1)) (loop))))))
  (parts #f))

(define (run-format parts . values)
  (if (pair? (write-parts parts values)) (error "format: too many values")))

;; Returns the values that are left.
(define (write-parts parts values)
  (define (value) (if (pair? values) (car values) (error "format: too few values")))
  (match parts
    (() values)
    (((? string? s) . rest) (write-string s) (write-parts rest values))
    ((('display) . rest) (display (value)) (write-parts rest (cdr values)))
    ((('write) . rest) (write (value)) (write-parts rest (cdr values)))
    ((('number width) . rest) (write-padded (number->string (value)) width) (write-parts rest (cdr values)))
    ((('each . body) . rest)
     (for-each (lambda (l) (if (pair? (write-parts body l)) (error "format: too many values in a list"))) (value))
     (write-parts rest (cdr values)))))

(define (write-padded s width)
  (let loop ((n (string-length s))) (if (< n width) (begin (write-string " ") (loop (+ n 1)))))
  (write-string s))

(define-language format (read read-format) (run run-format))
