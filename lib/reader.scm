;;; reader.scm -- from text to data.
;;;
;;; A recursive descent parser. The procedures named %read-... take the port and
;;; `note', which is called with each pair made and the number of the line where
;;; its car starts (#f when nobody cares).
;;;
;;; Syntax errors are conditions of kind `read', whose message is of the form
;;; "file:line:column: what is wrong".

;; The next datum, or eof.
(define (read . port) (read-with-positions (%input-or-stdin port) #f))

(define (read-with-positions port note)
  (if (< (%skip-blanks port) 0) (eof-object) (%read-datum port note)))

;; All the data in a string, as a list.
(define (read-from-string s)
  (let ((port (open-input-string s)))
    (let loop ()
      (let ((x (read port)))
        (if (eof-object? x) '() (cons x (loop)))))))

;;; ---------------------------------------------------------------- Errors

;; A position is (line . column).
(define (%position port) (cons (input-port-line port) (input-port-column port)))

(define (%syntax-error port position message)
  (raise (make-condition
          'read
          (string-append (input-port-name port) ":" (number->string (car position)) ":"
                         (number->string (cdr position)) ": " message)
          '())))

;;; ---------------------------------------------------------------- Blanks and tokens

(define (%blank? b) (or (eq? b 32) (and (<= 9 b) (<= b 13))))

;; Whitespace, one of ()[]";' or the end of the file.
(define (%delimiter? b)
  (or (%blank? b)
      (eq? b 40) (eq? b 41) (eq? b 34) (eq? b 59) (eq? b 39) (eq? b 91) (eq? b 93) (eq? b -1)))

;; Skip whitespace and comments. Return the byte that comes next, or -1.
(define (%skip-blanks port)
  (let ((b (%peek port 0)))
    (cond ((%blank? b) (%skip! port) (%skip-blanks port))
          ((eq? b 59) (%skip-line port) (%skip-blanks port))
          ((and (eq? b 35) (%skip-comment? port)) (%skip-blanks port))
          (else b))))

;; At a #: skip the comment that starts there, or return #f.
(define (%skip-comment? port)
  (let ((next (%peek port 1)) (start (%position port)))
    (cond ((eq? next 124) (%skip-block port) #t)
          ((eq? next 59)
           (%take port 2)
           (when (< (%skip-blanks port) 0) (%syntax-error port start "nothing after #;"))
           (%read-datum port #f)
           #t)
          ;; #! at the very start, for scripts
          ((and (eq? next 33) (equal? start '(1 . 1))) (%skip-line port) #t)
          (else #f))))

(define (%skip-line port)
  (let ((b (%peek port 0)))
    (unless (or (eq? b 10) (eq? b -1)) (%skip! port) (%skip-line port))))

(define (%skip-block port)              ; at #|; these comments nest
  (define start (%position port))
  (%take port 2)
  (let loop ((depth 1))
    (when (> depth 0)
      (let ((b (%peek port 0)) (next (%peek port 1)))
        (cond ((eq? b -1) (%syntax-error port start "comment without end"))
              ((and (eq? b 124) (eq? next 35)) (%take port 2) (loop (- depth 1)))
              ((and (eq? b 35) (eq? next 124)) (%take port 2) (loop (+ depth 1)))
              (else (%skip! port) (loop depth)))))))

;; Take the next k bytes and those after them, up to a delimiter.
(define (%read-token port k)
  (if (%delimiter? (%peek port k)) (%take port k) (%read-token port (+ k 1))))

;;; ---------------------------------------------------------------- Data

;; There are no blanks before the datum.
(define (%read-datum port note)
  (let ((b (%peek port 0)))
    (case b
      ((40) (%read-list port note 41))  ; ( )
      ((91) (%read-list port note 93))  ; [ ]
      ((39) (%read-prefixed port note 1 'quote))
      ((96) (%read-prefixed port note 1 'quasiquote))
      ((44)
       (if (eq? (%peek port 1) 64)
           (%read-prefixed port note 2 'unquote-splicing)
           (%read-prefixed port note 1 'unquote)))
      ((34) (%read-string port))
      ((35) (%read-hash port note))
      ((41) (%syntax-error port (%position port) "unexpected )"))
      ((93) (%syntax-error port (%position port) "unexpected ]"))
      (else (%read-atom port)))))

(define (%read-atom port)
  (let ((start (%position port)))
    (let ((token (%read-token port 0)))
      (let ((b (byte-ref token 0)))
        (cond ((or (and (<= 48 b) (<= b 57)) (eq? b 43) (eq? b 45) (eq? b 46))
               ;; It starts with a digit, + - or a point: perhaps a number.
               (if (string=? token ".")
                   (%syntax-error port start "unexpected .")
                   (or (%token->number port start token 10) (string->symbol token))))
              ((eq? b 124) (%syntax-error port start "|symbols| are not supported"))
              (else (string->symbol token)))))))

(define (%token->number port start token radix)
  (try (lambda () (string->number token radix))
       (lambda (c) (%syntax-error port start (string-append "number out of range: " token)))))

;; 'x and the like: k is the length of the prefix.
(define (%read-prefixed port note k name)
  (let ((start (%position port)))
    (%take port k)
    (when (< (%skip-blanks port) 0) (%syntax-error port start "nothing after this prefix"))
    (let ((line (input-port-line port)))
      (let ((last (cons (%read-datum port note) '())))
        (let ((form (cons name last)))
          (when note (note last line) (note form (car start)))
          form)))))

(define (%read-list port note close)
  (define start (%position port))
  (define head (cons #f '()))           ; the list grows after this pair
  (define (next)                        ; next byte that is not blank
    (let ((b (%skip-blanks port)))
      (if (eq? b -1) (%syntax-error port start "end of file in the list that starts here") b)))
  (define (dotted-tail last)
    (%skip! port)
    (next)
    (set-cdr! last (%read-datum port note))
    (unless (eq? (next) close)
      (%syntax-error port (%position port) "expected the end of the list")))
  (%skip! port)
  (let loop ((last head))
    (let ((b (next)))
      (cond ((eq? b close))
            ((and (eq? b 46) (%delimiter? (%peek port 1)) (not (eq? last head)))
             (dotted-tail last))
            (else
             ;; The first pair of a list is where the list starts.
             (let ((line (if (eq? last head) (car start) (input-port-line port))))
               (let ((pair (cons (%read-datum port note) '())))
                 (when note (note pair line))
                 (set-cdr! last pair)
                 (loop pair)))))))
  (%skip! port)
  (cdr head))

;; What starts with #, except comments.
(define (%read-hash port note)
  (define start (%position port))
  (define (bad token) (%syntax-error port start (string-append "bad syntax: " token)))
  (case (%peek port 1)
    ((40)
     (%skip! port)
     (let ((l (%read-list port note 41)))
       (if (list? l) (%list->vector l) (%syntax-error port start "dot in a vector"))))
    ((92) (%read-character port bad))
    (else
     (let ((token (%read-token port 1)))
       (cond ((string=? token "#t") #t)
             ((string=? token "#f") #f)
             ((string-prefix? "#x" token)
              (let ((digits (substring token 2 (string-length token))))
                (or (%token->number port start digits 16) (bad token))))
             (else (bad token)))))))

;; #\ then any character, or a name. The first character belongs to the token
;; even if it is a delimiter.
(define (%read-character port bad)
  (%take port 2)
  (let ((b (%peek port 0)))
    (cond ((eq? b -1) (bad "#\\"))
          ((%delimiter? b) (%skip! port) (integer->char b))
          (else
           (let ((size (%char-size port)))
             (let ((token (%read-token port size)))
               (or (if (= (string-length token) size)
                       (%utf8-ref token 0 size)
                       (let ((named (find (lambda (p) (string=? (cdr p) token)) %char-names)))
                         (if named
                             (car named)
                             (and (eq? b 120) ; x
                                  (%hex->char (substring token 1 (string-length token)))))))
                   (bad (string-append "#\\" token)))))))))

;; The character whose code is written with 1 to 6 hexadecimal digits, or #f.
(define (%hex->char s)
  (and (<= 1 (string-length s)) (<= (string-length s) 6)
       (%digit (byte-ref s 0) 16)       ; not a sign
       (let ((n (string->number s 16)))
         (and n
              (or (< n #xD800) (and (< #xDFFF n) (< n #x110000)))
              (integer->char n)))))

(define (%read-string port)
  (let ((start (%position port)) (out (open-output-string)))
    (%skip! port)
    (let loop ()
      (let ((b (%peek port 0)))
        (cond ((eq? b 34) (%skip! port) (get-output-string out))
              ((eq? b 92) (%read-escape port out) (loop))
              ((eq? b -1) (%syntax-error port start "end of file in the string that starts here"))
              (else (%skip! port) (%put-byte b out) (loop)))))))

;; Backslash and what follows. \xHH; denotes a byte up to FF, since strings are
;; made of bytes, and the UTF-8 encoding of a character from 100 on.
(define (%read-escape port out)
  (define start (%position port))
  (define (bad) (%syntax-error port start "bad escape in string"))
  (define (simple b) (%take port 2) (%put-byte b out))
  (case (%peek port 1)
    ((110) (simple 10))                 ; n
    ((116) (simple 9))                  ; t
    ((114) (simple 13))                 ; r
    ((48) (simple 0))                   ; 0
    ((92) (simple 92))
    ((34) (simple 34))
    ((120)                              ; x
     (%take port 2)
     (let ((c (%hex->char (%read-token port 0))))
       (cond ((not (and c (eq? (%peek port 0) 59))) (bad))
             (else
              (%skip! port)
              (if (< (char->integer c) 256)
                  (%put-byte (char->integer c) out)
                  (%put-char c out))))))
    (else (bad))))
