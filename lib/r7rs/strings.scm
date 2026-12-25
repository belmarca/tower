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

(define (%subtext t start end)
  (let ((r (make-text (make-string (- end start) 0))))
    (%text-copy! r 0 t start end)
    r))

;;; ---------------------------------------------------------------- UTF-8

;; See utf-8.scm. What it gets is a copy, which it returns if there is nothing to convert.
(define (utf8->text bytes) (%utf8-range->text bytes 0 (string-length bytes)))
(define (%bytes->text bytes) (make-text (%utf8->chars bytes)))    ; if nobody else has these bytes
(define (text->utf8 t) (%utf8 t 'string->utf8))
(define (%utf8 t who) (let ((chars (%chars t who))) (%chars-range->utf8 chars 0 (%chars-length chars))))

;; A sequence that the end of the range cuts off is not well-formed.
(define (%utf8-range->text bytes start end) (make-text (%utf8->chars (substring bytes start end))))
(define (%text-range->utf8 t start end) (%chars-range->utf8 (text-chars t) start end))
(define (%chars-range->utf8 chars start end)
  (%chars->utf8 (if (string? chars) (substring chars start end) (subvector chars start end))))

(define (r7:utf8->string bytes . range)
  (%with-range 'utf8->string range (string-length (%bytes bytes 'utf8->string))
    (lambda (start end) (%utf8-range->text bytes start end))))
(define (r7:string->utf8 t . range)
  (%with-range 'string->utf8 range (%chars-length (%chars t 'string->utf8))
    (lambda (start end) (%text-range->utf8 t start end))))

;;; ---------------------------------------------------------------- Basic operations

(define (r7:string? x) (text? x))
(define (r7:string-length t) (%chars-length (%chars t 'string-length)))
(define (r7:string-ref t i)
  (let ((chars (%chars t 'string-ref)))
    (if (string? chars)
        (integer->char (byte-ref chars (%index i (string-length chars) t 'string-ref)))
        (vector-ref chars (%index i (vector-length chars) t 'string-ref)))))

(define (r7:string-set! t i c)
  (let ((chars (%chars t 'string-set!)) (n (%code c 'string-set!)))
    (cond ((vector? chars) (vector-set! chars (%index i (vector-length chars) t 'string-set!) c))
          ((< n 256) (byte-set! chars (%index i (string-length chars) t 'string-set!) n))
          (else (set-text-chars! t (%widen chars)) (r7:string-set! t i c)))))

(define (r7:make-string n . fill)
  (let ((code (if (pair? fill) (%code (car fill) 'make-string) 32)))
    (make-text (let ((n (%length n 'make-string))) (if (< code 256) (make-string n code) (make-vector n (car fill)))))))

(define (r7:string . chars) (%list->text chars 'string))
(define (r7:list->string chars)
  (if (list? chars) (%list->text chars 'list->string) (%wrong 'list->string "not a list" chars)))

(define (%list->text chars who)
  (let* ((wide? (any (lambda (c) (>= (%code c who) 256)) chars))
         (n (length chars))
         (t (make-text (if wide? (make-vector n #\nul) (make-string n 0)))))
    (let loop ((i 0) (l chars))
      (if (null? l) t (begin (r7:string-set! t i (car l)) (loop (+ i 1) (cdr l)))))))

(define (%text->list t start end)
  (let ((chars (text-chars t)))
    (let loop ((i (- end 1)) (l '()))
      (if (< i start) l (loop (- i 1) (cons (%chars-ref chars i) l))))))

(define (%all-characters t who) (%text->list t 0 (%chars-length (%chars t who))))
(define (r7:string->list t . range)
  (%with-range 'string->list range (%chars-length (%chars t 'string->list)) (lambda (start end) (%text->list t start end))))
(define (r7:substring t start end)
  (if (and (fixnum? start) (fixnum? end) (<= 0 start end (%chars-length (%chars t 'substring))))
      (%subtext t start end)
      (%trap-in 'substring start end)))
(define (r7:string-copy t . range)
  (%with-range 'string-copy range (%chars-length (%chars t 'string-copy)) (lambda (start end) (%subtext t start end))))

(define (r7:string-copy! to at from . range)
  (%with-range 'string-copy! range (%chars-length (%chars from 'string-copy!))
    (lambda (start end)
      (if (not (and (fixnum? at) (<= 0 at (- (%chars-length (%chars to 'string-copy!)) (- end start)))))
          (%wrong 'string-copy! "so many characters do not fit at" at))
      (%text-copy! to at from start end))))

(define (r7:string-fill! t c . range)
  (%with-range 'string-fill! range (%chars-length (%chars t 'string-fill!))
    (lambda (start end) (do ((i start (+ i 1))) ((= i end)) (r7:string-set! t i c)))))

(define (r7:string-append . l)
  (let ((r (make-text (make-string (fold-left (lambda (n t) (+ n (%chars-length (%chars t 'string-append)))) 0 l) 0))))
    (fold-left (lambda (at t) (%text-copy! r at t 0 (%text-length t)) (+ at (%text-length t))) 0 l)
    r))

(define (r7:string->vector t . range)
  (%with-range 'string->vector range (%chars-length (%chars t 'string->vector))
    (lambda (start end) (list->vector (%text->list t start end)))))
(define (r7:vector->string v . range)
  (%with-range 'vector->string range (vector-length (%vector v 'vector->string))
    (lambda (start end) (%list->text (vector->list (subvector v start end)) 'vector->string))))

;; f gets the characters at the same position of all strings, up to the end of
;; the shortest.
(define (r7:string-for-each f t . more)
  (apply for-each f (map (lambda (t) (%all-characters t 'string-for-each)) (cons t more))))
(define (r7:string-map f t . more)
  (%list->text (apply map f (map (lambda (t) (%all-characters t 'string-map)) (cons t more))) 'string-map))

;;; ---------------------------------------------------------------- Comparison

(define (%text=? a b)
  (let ((x (%chars a 'string=?)) (y (%chars b 'string=?)))
    (if (and (string? x) (string? y)) (string=? x y) (eq? 0 (%chars-order x y)))))

;; -1, 0 or 1: by code points, a proper prefix first.
(define (%chars-order x y)
  (let ((nx (%chars-length x)) (ny (%chars-length y)))
    (let loop ((i 0))
      (cond ((= i nx) (if (= i ny) 0 -1))
            ((= i ny) 1)
            (else
             (let ((cx (%chars-ref x i)) (cy (%chars-ref y i)))
               (cond ((eq? cx cy) (loop (+ i 1))) ((char<? cx cy) -1) (else 1))))))))

(define-macro (%define-string-comparison op)
  (let ((name (symbol-append "r7:string" op "?")) (ci (symbol-append "r7:string-ci" op "?")))
    `(begin
       (define (,name a . l)
         (%chain (lambda (a b) (,op (%chars-order (%chars a ',(symbol-append "string" op "?")) (%chars b ',(symbol-append "string" op "?"))) 0)) a l))
       (define (,ci a . l)
         (let ((fold (lambda (t) (%fold-text t ',(symbol-append "string-ci" op "?"))))) (apply ,name (fold a) (map fold l)))))))
(%define-string-comparison =)
(%define-string-comparison <)
(%define-string-comparison >)
(%define-string-comparison <=)
(%define-string-comparison >=)

;;; ---------------------------------------------------------------- Case

;; Convert the characters one by one, except those that become several.
(define (%convert-case t convert expansions who)
  (%list->text
   (append-map (lambda (c)
                 (if (%ascii? c)
                     (list (convert c))
                     (let ((l (memv (char->integer c) expansions)))
                       (if l (string->list (cadr l)) (list (convert c))))))
               (%all-characters t who))
   who))

(define (r7:string-upcase t) (%convert-case t r7:char-upcase (vector->list %upper-expansions) 'string-upcase))
(define (r7:string-foldcase t) (%fold-text t 'string-foldcase))
(define (%fold-text t who) (%convert-case t r7:char-foldcase (vector->list %folded-expansions) who))

;; A capital sigma that ends a word becomes a final sigma; and a capital I with a dot gets two characters.
(define (r7:string-downcase t)
  (define (convert l after-letter?)
    (if (null? l)
        '()
        (let ((c (car l)))
          (define (then . new) (append new (convert (cdr l) (r7:char-alphabetic? c))))
          (cond ((eq? c #\x130) (then #\i #\x307))
                ((and (eq? c #\x3A3) after-letter? (not (and (pair? (cdr l)) (r7:char-alphabetic? (cadr l)))))
                 (then #\x3C2))
                (else (then (r7:char-downcase c)))))))
  (%list->text (convert (%all-characters t 'string-downcase) #f) 'string-downcase))

;;; ---------------------------------------------------------------- Symbols and numbers

(define (r7:symbol->string s) (utf8->text (if (symbol? s) (symbol-name s) (%wrong 'symbol->string "not a symbol" s))))
(define (r7:string->symbol t) (string->symbol (%utf8 t 'string->symbol)))
(define-macro (%define-equal name type? text)
  `(define ,(symbol-append "r7:" name)
     (case-lambda
       ((a b) (if (,type? a) (if (,type? b) (eq? a b) (%wrong ',name ,text b)) (%wrong ',name ,text a)))
       ((a . l)
        (for-each (lambda (b) (if (not (,type? b)) (%wrong ',name ,text b))) (cons a l))
        (every (lambda (b) (eq? a b)) l)))))
(%define-equal symbol=? symbol? "not a symbol")
(%define-equal boolean=? boolean? "not a boolean")

(define r7:number->string
  (case-lambda
    ((x) (if (%quick-number? x) (make-text (%number->bytes x)) (r7:number->string x 10)))
    ((x radix) (make-text (if (%complex? x) (%complex-arithmetic 'number->string x radix) (exact:number->string x radix))))))
(define (r7:string->number t . radix)
  (let ((chars (%chars t 'string->number)) (radix (if (pair? radix) (%radix radix 'string->number t) 10)))
    (or (and (eq? radix 10) (string? chars) (%parse-short chars 0 (string-length chars)))
        (%parse-any-number (text->utf8 t) radix))))
