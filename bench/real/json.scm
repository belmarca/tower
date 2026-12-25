;;; JSON: a reader and a writer. A document of orders is made, written to a string, read back, compared, changed and queried.
;;; null is the symbol null, an array a vector, an object an association list with strings as keys.

(import (scheme base) (scheme char) (scheme write) (srfi 1) (srfi 69))

;;; ---- Reading

(define-record-type json-error
  (make-json-error message position)
  json-error?
  (message json-error-message)
  (position json-error-position))

;; A port that knows how far it has been read.
(define-record-type source
  (make-source port position)
  source?
  (port source-port)
  (position source-position set-source-position!))

(define (peek src) (peek-char (source-port src)))

(define (next! src)
  (set-source-position! src (+ 1 (source-position src)))
  (read-char (source-port src)))

(define (fail src message)
  (raise (make-json-error message (source-position src))))

(define (skip-whitespace! src)
  (let ((c (peek src)))
    (when (and (char? c) (char-whitespace? c))
      (next! src)
      (skip-whitespace! src))))

(define (expect! src char)
  (skip-whitespace! src)
  (unless (eqv? (peek src) char)
    (fail src (string-append "expected " (string char))))
  (next! src))

(define (read-value src)
  (skip-whitespace! src)
  (let ((c (peek src)))
    (cond ((eof-object? c) (fail src "unexpected end"))
          ((char=? c #\{) (next! src) (read-object src))
          ((char=? c #\[) (next! src) (read-array src))
          ((char=? c #\") (next! src) (read-string-body src))
          ((or (char-numeric? c) (char=? c #\-)) (read-number src))
          ((char-alphabetic? c) (read-word src))
          (else (fail src "unexpected character")))))

;; Reads what read-item reads, separated by commas, until the character close.
(define (read-sequence src close read-item)
  (skip-whitespace! src)
  (if (eqv? (peek src) close)
      (begin (next! src) '())
      (let loop ((items (list (read-item src))))
        (skip-whitespace! src)
        (let ((c (next! src)))
          (cond ((eqv? c close) (reverse items))
                ((eqv? c #\,) (loop (cons (read-item src) items)))
                (else (fail src "expected a comma or the end")))))))

(define (read-array src)
  (list->vector (read-sequence src #\] read-value)))

(define (read-object src)
  (read-sequence src #\}
                 (lambda (src)
                   (expect! src #\")
                   (let ((key (read-string-body src)))
                     (expect! src #\:)
                     (cons key (read-value src))))))

(define (read-string-body src)
  (let ((out (open-output-string)))
    (let loop ()
      (let ((c (next! src)))
        (cond ((eof-object? c) (fail src "string without end"))
              ((char=? c #\") (get-output-string out))
              ((char=? c #\\)
               (write-char (read-escape src) out)
               (loop))
              (else (write-char c out) (loop)))))))

(define (read-escape src)
  (let ((c (next! src)))
    (case c
      ((#\n) #\newline)
      ((#\t) #\tab)
      ((#\r) #\return)
      ((#\" #\\ #\/) c)
      ((#\u)
       (let* ((digits (let loop ((k 4) (digits '()))
                        (if (= k 0)
                            (list->string (reverse digits))
                            (loop (- k 1) (cons (next! src) digits)))))
              (code (string->number digits 16)))
         (if code
             (integer->char code)
             (fail src "bad escape"))))
      (else (fail src "unknown escape")))))

(define (read-while src good?)
  (let loop ((chars '()))
    (let ((c (peek src)))
      (if (and (char? c) (good? c))
          (loop (cons (next! src) chars))
          (list->string (reverse chars))))))

(define (read-number src)
  (let ((text (read-while src (lambda (c) (or (char-numeric? c) (memv c '(#\- #\+ #\. #\e #\E)))))))
    (or (string->number text)
        (fail src (string-append "bad number " text)))))

(define (read-word src)
  (let ((word (read-while src char-alphabetic?)))
    (cond ((string=? word "true") #t)
          ((string=? word "false") #f)
          ((string=? word "null") 'null)
          (else (fail src (string-append "unknown word " word))))))

(define (string->json text)
  (let* ((src (make-source (open-input-string text) 0))
         (value (read-value src)))
    (skip-whitespace! src)
    (unless (eof-object? (peek src))
      (fail src "something after the value"))
    value))

;;; ---- Writing

(define (write-separated write-item items out)
  (unless (null? items)
    (write-item (car items) out)
    (for-each (lambda (item)
                (write-char #\, out)
                (write-item item out))
              (cdr items))))

(define (write-json-string s out)
  (write-char #\" out)
  (string-for-each
   (lambda (c)
     (case c
       ((#\") (write-string "\\\"" out))
       ((#\\) (write-string "\\\\" out))
       ((#\newline) (write-string "\\n" out))
       ((#\tab) (write-string "\\t" out))
       (else
        (if (char<? c #\space)
            (let ((hex (number->string (char->integer c) 16)))
              (write-string "\\u" out)
              (write-string (make-string (- 4 (string-length hex)) #\0) out)
              (write-string hex out))
            (write-char c out)))))
   s)
  (write-char #\" out))

;; Some Schemes write .5 and 3. where JSON wants 0.5 and 3.0.
(define (json-number x)
  (let ((s (number->string x)))
    (if (exact? x)
        s
        (let* ((s (if (char=? (string-ref s 0) #\.) (string-append "0" s) s))
               (last (string-ref s (- (string-length s) 1))))
          (if (char=? last #\.) (string-append s "0") s)))))

(define (write-json value out)
  (cond ((eq? value #t) (write-string "true" out))
        ((eq? value #f) (write-string "false" out))
        ((eq? value 'null) (write-string "null" out))
        ((number? value) (write-string (json-number value) out))
        ((string? value) (write-json-string value out))
        ((vector? value)
         (write-char #\[ out)
         (write-separated write-json (vector->list value) out)
         (write-char #\] out))
        ((list? value)
         (write-char #\{ out)
         (write-separated (lambda (member out)
                            (write-json-string (car member) out)
                            (write-char #\: out)
                            (write-json (cdr member) out))
                          value out)
         (write-char #\} out))
        (else (error "not a JSON value" value))))

(define (json->string value)
  (let ((out (open-output-string)))
    (write-json value out)
    (get-output-string out)))

;;; ---- Working with documents

;; (json-ref document "customer" "name"), (json-ref document "lines" 0): #f if it is not there.
(define (json-ref value . path)
  (cond ((null? path) value)
        ((and (string? (car path)) (pair? value))
         (let ((member (assoc (car path) value)))
           (and member (apply json-ref (cdr member) (cdr path)))))
        ((and (vector? value) (< -1 (car path) (vector-length value)))
         (apply json-ref (vector-ref value (car path)) (cdr path)))
        (else #f)))

;; Apply f to every value in the document, from the inside out.
(define (json-map f value)
  (f (cond ((vector? value) (vector-map (lambda (v) (json-map f v)) value))
           ((pair? value) (map (lambda (member) (cons (car member) (json-map f (cdr member)))) value))
           (else value))))

(define (json-depth value)
  (cond ((vector? value) (+ 1 (fold max 0 (map json-depth (vector->list value)))))
        ((pair? value) (+ 1 (fold max 0 (map (lambda (m) (json-depth (cdr m))) value))))
        (else 0)))

;;; ---- A document

(define seed 20240607)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define (pick vector) (vector-ref vector (random (vector-length vector))))

(define names '#("Ada" "Grace" "Alan" "Edsger" "Barbara" "John \"Mac\"" "Donald" "Frances" "Kurt" "Haskell"))
(define goods '#("bolt" "nut" "washer 3/8\"" "gear\tbox" "back\\slash" "spring" "wheel" "axle" "two\nlines" "na\xEF;ve caf\xE9;"))
(define cities '#("Montr\xE9;al" "Paris" "Z\xFC;rich" "Oslo" "Lisboa"))

(define (make-line)
  (let* ((what (pick goods))
         (count (+ 1 (random 20)))
         (price (inexact (/ (random 20000) 16))))
    (list (cons "item" what) (cons "count" count) (cons "price" price) (cons "gift" (= 0 (random 5))))))

(define (build-vector n make)
  (let ((v (make-vector n)))
    (do ((i 0 (+ i 1))) ((= i n) v)
      (vector-set! v i (make)))))

(define (make-order id)
  (let* ((name (pick names))
         (city (pick cities))
         (note (if (= 0 (random 3)) (string (integer->char (+ 1 (random 40))) #\x) 'null))
         (lines (build-vector (random 8) make-line)))
    (list (cons "id" id)
          (cons "customer" (list (cons "name" name) (cons "city" city) (cons "tags" '#())))
          (cons "note" note)
          (cons "lines" lines))))

(define (make-document n)
  (let loop ((id 1) (orders '()))
    (if (> id n)
        (list (cons "version" 1) (cons "orders" (list->vector (reverse orders))))
        (loop (+ id 1) (cons (make-order id) orders)))))

(define (order-total order)
  (fold (lambda (line sum) (+ sum (* (json-ref line "count") (json-ref line "price"))))
        0
        (vector->list (json-ref order "lines"))))

(define (totals-by-city document)
  (let ((table (make-hash-table string=?)))
    (vector-for-each
     (lambda (order)
       (hash-table-update!/default table (json-ref order "customer" "city")
                                   (lambda (sum) (+ sum (order-total order)))
                                   0))
     (json-ref document "orders"))
    table))

(define (raise-prices document)
  (json-map (lambda (value) (if (and (number? value) (inexact? value)) (* value 1.25) value)) document))

(define (try-to-read text)
  (guard (e ((json-error? e)
             (string-append (json-error-message e) " at " (number->string (json-error-position e)))))
    (json->string (string->json text))))

(define (show . things) (for-each display things) (newline))

(define (main orders rounds)
  (let loop ((k 0) (document (make-document orders)))
    (if (< k rounds)
        (let* ((text (json->string document))
               (again (string->json text)))
          (unless (equal? document again) (error "not the same after reading"))
          (when (= k 0) (show "characters: " (string-length text) ", depth " (json-depth again)))
          (loop (+ k 1) (if (odd? k) (raise-prices again) again)))
        (let ((totals (totals-by-city document)))
          (vector-for-each
           (lambda (city) (show city ": " (exact (round (hash-table-ref/default totals city 0)))))
           cities))))
  (show (json->string (json-ref (make-document 3) "orders" 2)))
  (for-each (lambda (text) (show text " => " (try-to-read text)))
            '("[1, 2,, 3]" "{\"a\": [true, false, null], \"b\" : -12.5e1}" "[\"\\u0041\\n\"]" "{\"a\" 1}" "[1, 2" "tru" "[] 1" "\"\\x\"")))

(main 3000 12)
