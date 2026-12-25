;;; strings.scm -- strings of characters, and symbols.
;;;
;;; The strings of the core are sequences of bytes. In R7RS programs they play
;;; the part of bytevectors, and what the program calls a string is a `text': a
;;; record that points to the characters, which are
;;;
;;;   - a core string, one byte per character, if all of them are below 256; or
;;;   - a vector of characters.
;;;
;;; So string-ref takes constant time, and most strings are compact. Storing a
;;; larger character in a string of the first kind converts it to the second.
;;; Text goes to and comes from the outside as UTF-8.

(define-record text chars)

;; The name of a symbol must never change: the symbol would be in the table of symbols under a wrong hash. But to copy it
;; each time that symbol->string is called would be a waste. So the result is a constant text, with the same characters:
;; a record of type text with one more field. Who reads need not know; who changes a text asks %check-variable first.
(define (%constant-text chars) (%record %type:text chars #t))
(define-layout (text-object value 2) (header word))
(define-primitive (%constant? (t value)) value (= (unsigned-shift-right (text-object-header t) 16) 3))
(define (%check-variable t who)         ; t is a text
  (if (%constant? t) (r7:error (string-append (symbol->string who) ": this string is constant:") t)))

;;; ---------------------------------------------------------------- Sequences of characters

(define (%chars-length chars) (if (string? chars) (string-length chars) (vector-length chars)))
(define (%chars-ref chars i) (if (string? chars) (integer->char (byte-ref chars i)) (vector-ref chars i)))

(define (%widen chars)
  (let ((v (make-vector (string-length chars) #\nul)))
    (do ((i 0 (+ i 1))) ((= i (string-length chars)) v)
      (vector-set! v i (integer->char (byte-ref chars i))))))

(define (%text-length t) (%chars-length (text-chars t)))

;; Copy characters start to end of `from' to position `at' of the text `to'.
(define (%text-copy! to at from start end)
  (let ((chars (text-chars from)))
    (if (and (vector? chars) (string? (text-chars to))) (set-text-chars! to (%widen (text-chars to))))
    (let ((dst (text-chars to)))
      (cond ((vector? chars) (vector-copy! dst at chars start (- end start)))
            ((string? dst) (string-copy! dst at chars start (- end start)))
            (else
             (do ((i start (+ i 1)) (j at (+ j 1))) ((= i end))
               (vector-set! dst j (integer->char (byte-ref chars i)))))))))

(define (%subtext t start end)          ; the range has been checked
  (let ((chars (text-chars t))) (make-text (if (string? chars) (substring chars start end) (subvector chars start end)))))

;; (%with-range who l n (lambda (start end) body ...)): the value of the body with the range given by the
;; optional arguments l, for a sequence of n elements.
(define-macro (%with-range who l n f)
  (let ((start (car (cadr f))) (end (cadr (cadr f))) (range (gensym "range")))
    `(let* ((,range ,l) (,start (if (pair? ,range) (car ,range) 0))
            (,end (if (and (pair? ,range) (pair? (cdr ,range))) (cadr ,range) ,n)))
       (if (and (fixnum? ,start) (fixnum? ,end) (<= 0 ,start ,end ,n)) (begin ,@(cddr f)) (%trap ,who ,start ,end)))))

;;; ---------------------------------------------------------------- UTF-8

;; See utf-8.scm. What it gets is a copy, which it returns if there is nothing to convert.
(define (utf8->text bytes) (%utf8-range->text bytes 0 (string-length bytes)))
(define (%bytes->text bytes) (make-text (%utf8->chars bytes)))    ; if nobody else has these bytes
(define (text->utf8 t) (%text-range->utf8 t 0 (%text-length t)))

;; A sequence that the end of the range cuts off is not well-formed.
(define (%utf8-range->text bytes start end) (make-text (%utf8->chars (substring bytes start end))))
(define (%text-range->utf8 t start end)
  (let ((chars (text-chars t)))
    (%chars->utf8 (if (string? chars) (substring chars start end) (subvector chars start end)))))

(define (r7:utf8->string bytes . range)
  (%with-range 'utf8->string range (string-length bytes)
    (lambda (start end) (%utf8-range->text bytes start end))))
(define (r7:string->utf8 t . range)
  (%with-range 'string->utf8 range (%text-length t)
    (lambda (start end) (%text-range->utf8 t start end))))

;;; ---------------------------------------------------------------- Basic operations

(define (r7:string? x) (text? x))
(define (r7:string-length t) (%text-length t))
(define (r7:string-ref t i)
  (let ((chars (text-chars t)))
    (if (string? chars) (integer->char (byte-ref chars i)) (vector-ref chars i))))

(define (r7:string-set! t i c)
  (let ((chars (text-chars t)) (n (char->integer c)))
    (cond ((%constant? t) (%check-variable t 'string-set!))
          ((vector? chars) (vector-set! chars i c))
          ((< n 256) (byte-set! chars i n))
          (else (set-text-chars! t (%widen chars)) (r7:string-set! t i c)))))

(define (r7:make-string n . fill)
  (let ((code (if (pair? fill) (char->integer (car fill)) 32)))
    (make-text (if (< code 256) (make-string n code) (make-vector n (car fill))))))

(define (r7:string . chars) (%list->text chars))
(define (r7:list->string chars)
  (if (list? chars) (%list->text chars) (%trap 'list->string chars #f)))

(define (%list->text l)                 ; l is a proper list
  (let measure ((r l) (n 0) (most 0))
    (cond ((pair? r) (let ((code (char->integer (car r)))) (measure (cdr r) (+ n 1) (if (> code most) code most))))
          ((>= most 256) (make-text (list->vector l)))
          (else
           (let ((s (make-string n 0)))
             (let fill ((r l) (i 0))
               (if (and (pair? r) (< i n))
                   (begin (byte-set! s i (bitwise-and (char->integer (car r)) 255)) (fill (cdr r) (+ i 1)))
                   (make-text s))))))))

(define (%text->list t start end)
  (let ((chars (text-chars t)))
    (if (string? chars)
        (let loop ((i (- end 1)) (l '())) (if (< i start) l (loop (- i 1) (cons (integer->char (byte-ref chars i)) l))))
        (let loop ((i (- end 1)) (l '())) (if (< i start) l (loop (- i 1) (cons (vector-ref chars i) l)))))))

(define r7:string->list
  (case-lambda
    ((t) (%text->list t 0 (%text-length t)))
    ((t . range) (%with-range 'string->list range (%text-length t) (lambda (start end) (%text->list t start end))))))
(define (r7:substring t start end)
  (if (and (fixnum? start) (fixnum? end) (<= 0 start end (%text-length t))) (%subtext t start end) (%trap 'substring start end)))
(define r7:string-copy
  (case-lambda
    ((t) (%subtext t 0 (%text-length t)))
    ((t . range) (%with-range 'string-copy range (%text-length t) (lambda (start end) (%subtext t start end))))))

(define (r7:string-copy! to at from . range)
  (%check-variable (check-arg text? to 'string-copy!) 'string-copy!)
  (%with-range 'string-copy! range (%text-length from)
    (lambda (start end)
      (if (not (and (fixnum? at) (<= 0 at (- (%text-length to) (- end start))))) (%trap 'string-copy! at start))
      (%text-copy! to at from start end))))

(define (r7:string-fill! t c . range)
  (%check-variable (check-arg text? t 'string-fill!) 'string-fill!)
  (%with-range 'string-fill! range (%text-length t)
    (lambda (start end) (do ((i start (+ i 1))) ((= i end)) (r7:string-set! t i c)))))

(define r7:string-append
  (case-lambda
    ((a b)
     (let ((x (text-chars a)) (y (text-chars b)))
       (if (and (string? x) (string? y))
           (let* ((m (string-length x)) (n (string-length y)) (s (make-string (+ m n) 0)))
             (string-copy! s 0 x 0 m)
             (string-copy! s m y 0 n)
             (make-text s))
           (%append-texts (list a b)))))
    (l (%append-texts l))))
(define (%append-texts l)
  (let ((r (make-text (make-string (let length ((l l) (n 0)) (if (pair? l) (length (cdr l) (+ n (%text-length (car l)))) n)) 0))))
    (let copy ((l l) (at 0))
      (if (pair? l)
          (let ((n (%text-length (car l)))) (%text-copy! r at (car l) 0 n) (copy (cdr l) (+ at n)))
          r))))

(define (r7:string->vector t . range) (list->vector (apply r7:string->list t range)))
(define (r7:vector->string v . range)
  (%with-range 'vector->string range (vector-length v)
    (lambda (start end) (%list->text (vector->list (subvector v start end))))))

;; f gets the characters at the same position of all strings, up to the end of
;; the shortest.
(define r7:string-for-each
  (case-lambda
    ((f t) (let ((n (%text-length t))) (let loop ((i 0)) (when (< i n) (f (r7:string-ref t i)) (loop (+ i 1))))))
    ((f t . more) (apply for-each f (map r7:string->list (cons t more))))))
;; By way of a list: if a continuation of f is called again, the results of before must be unchanged.
(define r7:string-map
  (case-lambda
    ((f t)
     (let ((n (%text-length t)))
       (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (cons (f (r7:string-ref t i)) l)) (%list->text (reverse l))))))
    ((f t . more) (%list->text (apply map f (map r7:string->list (cons t more)))))))

;;; ---------------------------------------------------------------- Comparison

(define (%text=? a b)
  (let ((x (text-chars a)) (y (text-chars b)))
    (cond ((%same-contents? x y) #t) ((and (string? x) (string? y)) #f) (else (eq? 0 (%text-order a b))))))

;; -1, 0 or 1: by code points, a proper prefix first.
(define-primitive (%bytes-order (a value) (b value)) value
  (let* ((m (string-object-length a)) (n (string-object-length b)) (end (if (< m n) m n))
         (p (string-object-bytes a)) (q (string-object-bytes b)))
    (let loop ((i 0))
      (if (< i end)
          (let ((x (load-byte (+ p i))) (y (load-byte (+ q i))))
            (if (= x y) (loop (+ i 1)) (word->fixnum (if (< x y) -1 1))))
          (word->fixnum (if (= m n) 0 (if (< m n) -1 1)))))))
(define (%text-order a b)
  (let ((x (text-chars a)) (y (text-chars b)))
    (if (and (string? x) (string? y)) (%bytes-order x y) (%chars-order x y))))
(define (%chars-order x y)
  (let ((nx (%chars-length x)) (ny (%chars-length y)))
    (let loop ((i 0))
      (cond ((= i nx) (if (= i ny) 0 -1))
            ((= i ny) 1)
            (else
             (let ((cx (%chars-ref x i)) (cy (%chars-ref y i)))
               (cond ((eq? cx cy) (loop (+ i 1))) ((char<? cx cy) -1) (else 1))))))))

(define-macro (%define-string-comparison op)
  (let ((name (symbol-append "r7:string" op "?")) (ci (symbol-append "r7:string-ci" op "?"))
        (two (lambda (a b) (if (eq? op '=) `(%text=? ,a ,b) `(,op (%text-order ,a ,b) 0)))))
    `(begin
       (define ,name (case-lambda ((a b) ,(two 'a 'b)) ((a . l) (%chain (lambda (a b) ,(two 'a 'b)) a l))))
       (define (,ci a . l) (apply ,name (r7:string-foldcase a) (map r7:string-foldcase l))))))
(%define-string-comparison =)
(%define-string-comparison <)
(%define-string-comparison >)
(%define-string-comparison <=)
(%define-string-comparison >=)

;;; ---------------------------------------------------------------- Case

;; The text t with `change' added to all bytes from low to high, or #f if not all of it is ASCII.
(define (%convert-ascii t low high change)
  (let ((chars (text-chars t)))
    (if (and (string? chars) (%ascii-bytes? chars 0 (string-length chars)))
        (let ((r (string-copy chars)))
          (do ((i 0 (+ i 1))) ((= i (string-length r)) (make-text r))
            (let ((b (byte-ref r i))) (if (<= low b high) (byte-set! r i (+ b change))))))
        #f)))

;; Convert the characters one by one, except those that become several.
(define (%convert-case t convert expansions)
  (%list->text
   (append-map (lambda (c)
                 (if (%ascii? c)
                     (list (convert c))
                     (let ((l (memv (char->integer c) expansions)))
                       (if l (string->list (cadr l)) (list (convert c))))))
               (r7:string->list t))))

(define (r7:string-upcase t)
  (or (%convert-ascii t 97 122 -32) (%convert-case t r7:char-upcase (vector->list %upper-expansions))))
(define (r7:string-foldcase t)
  (or (%convert-ascii t 65 90 32) (%convert-case t r7:char-foldcase (vector->list %folded-expansions))))

;; A capital sigma that ends a word becomes a final sigma; and a capital I with a dot gets two characters.
(define (r7:string-downcase t) (or (%convert-ascii t 65 90 32) (%downcase t)))
(define (%downcase t)
  (define (convert l after-letter?)
    (if (null? l)
        '()
        (let ((c (car l)))
          (define (then . new) (append new (convert (cdr l) (r7:char-alphabetic? c))))
          (cond ((eq? c #\x130) (then #\i #\x307))
                ((and (eq? c #\x3A3) after-letter? (not (and (pair? (cdr l)) (r7:char-alphabetic? (cadr l)))))
                 (then #\x3C2))
                (else (then (r7:char-downcase c)))))))
  (%list->text (convert (r7:string->list t) #f)))

;;; ---------------------------------------------------------------- Symbols and numbers

(define (r7:symbol->string s) (%constant-text (%utf8->chars (symbol-name s))))
(define (r7:string->symbol t)           ; string->symbol copies the name if the symbol is new
  (let ((chars (text-chars t)))
    (string->symbol (if (and (string? chars) (%ascii-bytes? chars 0 (string-length chars))) chars (text->utf8 t)))))
(define r7:symbol=?
  (case-lambda
    ((a b) (check-arg symbol? a 'symbol=?) (check-arg symbol? b 'symbol=?) (eq? a b))
    ((a . l) (%all-same? symbol? 'symbol=? a l))))
(define r7:boolean=?
  (case-lambda
    ((a b) (check-arg boolean? a 'boolean=?) (check-arg boolean? b 'boolean=?) (eq? a b))
    ((a . l) (%all-same? boolean? 'boolean=? a l))))

(define (%all-same? type? who a l)
  (check-arg type? a who)
  (for-each (lambda (b) (check-arg type? b who)) l)
  (every (lambda (b) (eq? a b)) l))

(define (r7:number->string x . radix)
  (let ((radix (if (pair? radix) (car radix) 10)))
    (make-text (if (%complex? x) (%complex-arithmetic 'number->string x radix) (exact:number->string x radix)))))
(define (r7:string->number t . radix)
  (let ((radix (if (pair? radix) (%radix radix 'string->number (text->utf8 t)) 10)) (chars (text-chars t)))
    (or (and (eq? radix 10) (string? chars) (%parse-short chars 0 (string-length chars)))
        (%parse-any-number (text->utf8 t) radix))))
