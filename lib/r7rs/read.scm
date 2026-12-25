;;; read.scm -- from text to data, with the whole syntax of R7RS.
;;;
;;; The structure is that of the core's reader (lib/reader.scm), whose tools for
;;; tokens, positions and errors we use. Strings are read as texts, #u8(...) as
;;; core strings.

(define-record reader
  port                                  ; of the core
  note                                  ; called with each pair and its line, or #f
  fold?                                 ; after #!fold-case
  labels)                               ; ((number . datum or placeholder) ...) in the current datum

(define-record placeholder value)       ; for #n# inside of the datum that #n= labels

(define (r7:read . l)
  (let* ((p (if (pair? l) (car l) (%current-input))) (core (%input p #t 'read)))
    (if (not (port-reader p)) (set-port-reader! p (make-reader core #f #f '())))
    (%read-next (port-reader p))))

;; The next datum, or eof.
(define (%read-next r)
  (set-reader-labels! r '())
  (if (< (%r7-skip-blanks r) 0) (eof-object) (%r7-read-datum r)))

;; A constant of the program that cannot be static data (src/r7rs-compile.scm).
(define (%read-literal s) (%read-next (make-reader (open-input-string s) #f #f '())))

;;; ---------------------------------------------------------------- Blanks

;; Skip whitespace and comments. Return the byte that comes next, or -1.
(define (%r7-skip-blanks r)
  (let* ((port (reader-port r)) (b (%peek port 0)) (next (if (eq? b 35) (%peek port 1) 0)))
    (define (again) (%r7-skip-blanks r))
    (cond ((%blank? b) (%skip! port) (again))
          ((eq? b 59) (%skip-line port) (again))
          ((eq? next 124) (%skip-block port) (again))
          ((eq? next 59)
           (let ((start (%position port)))
             (%take port 2)
             (if (< (%r7-skip-blanks r) 0) (%syntax-error port start "nothing after #;"))
             (%r7-read-datum r)
             (again)))
          ((eq? next 33) (%read-directive r) (again))
          (else b))))

(define (%read-directive r)
  (let* ((port (reader-port r)) (start (%position port)))
    (if (and (equal? start '(1 . 1)) (memv (%peek port 2) '(47 32))) ; #!/bin/... for scripts
        (%skip-line port)
        (let ((token (%read-token port 2)))
          (cond ((string=? token "#!fold-case") (set-reader-fold?! r #t))
                ((string=? token "#!no-fold-case") (set-reader-fold?! r #f))
                (else (%syntax-error port start (string-append "unknown directive: " token))))))))

;;; ---------------------------------------------------------------- Data

;; There are no blanks before the datum.
(define (%r7-read-datum r)
  (let* ((port (reader-port r)) (b (%peek port 0)))
    (case b
      ((40) (%r7-read-list r 41))
      ((91) (%r7-read-list r 93))
      ((39) (%r7-read-prefixed r 1 'quote))
      ((96) (%r7-read-prefixed r 1 'quasiquote))
      ((44)
       (if (eq? (%peek port 1) 64)
           (%r7-read-prefixed r 2 'unquote-splicing)
           (%r7-read-prefixed r 1 'unquote)))
      ((34) (utf8->text (%read-quoted port)))
      ((124) (%make-symbol r (%read-quoted port)))
      ((35) (%r7-read-hash r))
      ((41) (%syntax-error port (%position port) "unexpected )"))
      ((93) (%syntax-error port (%position port) "unexpected ]"))
      (else
       (let ((start (%position port)) (token (%read-token port 1)))
         (cond ((string=? token ".") (%syntax-error port start "unexpected ."))
               ((and (or (<= 48 b 57) (memv b '(43 45 46))) (%parse-any-number token 10)))
               (else (%make-symbol r token))))))))

(define (%make-symbol r name)
  (string->symbol (if (reader-fold? r) (text->utf8 (r7:string-foldcase (utf8->text name))) name)))

;; 'x and the like: k is the length of the prefix.
(define (%r7-read-prefixed r k name)
  (let* ((port (reader-port r)) (note (reader-note r)) (start (%position port)))
    (%take port k)
    (if (< (%r7-skip-blanks r) 0) (%syntax-error port start "nothing after this prefix"))
    (let* ((line (input-port-line port)) (last (cons (%r7-read-datum r) '())) (form (cons name last)))
      (when note (note last line) (note form (car start)))
      form)))

(define (%r7-read-list r close)
  (define port (reader-port r))
  (define note (reader-note r))
  (define start (%position port))
  (define head (cons #f '()))           ; the list grows after this pair
  (define (next)                        ; next byte that is not blank
    (let ((b (%r7-skip-blanks r)))
      (if (eq? b -1) (%syntax-error port start "end of file in the list that starts here") b)))
  (%skip! port)
  (let loop ((last head))
    (let ((b (next)))
      (cond ((eq? b close))
            ((and (eq? b 46) (%at-delimiter? port 1) (not (eq? last head)))
             (%skip! port)
             (next)
             (set-cdr! last (%r7-read-datum r))
             (if (not (eq? (next) close))
                 (%syntax-error port (%position port) "expected the end of the list")))
            (else
             (let* ((line (if (eq? last head) (car start) (input-port-line port)))
                    (pair (cons (%r7-read-datum r) '())))
               (when note (note pair line))
               (set-cdr! last pair)
               (loop pair))))))
  (%skip! port)
  (cdr head))

;; What starts with #, except comments and directives.
(define (%r7-read-hash r)
  (define port (reader-port r))
  (define start (%position port))
  (define (bad token) (%syntax-error port start (string-append "bad syntax: " token)))
  (define (elements)
    (let ((l (%r7-read-list r 41)))
      (if (list? l) l (%syntax-error port start "dot in a vector"))))
  (let ((b (%peek port 1)))
    (cond ((eq? b 40) (%skip! port) (list->vector (elements)))
          ((eq? b 39) (%r7-read-prefixed r 2 'syntax))
          ((eq? b 96) (%r7-read-prefixed r 2 'quasisyntax))
          ((eq? b 44) (if (eq? (%peek port 2) 64) (%r7-read-prefixed r 3 'unsyntax-splicing) (%r7-read-prefixed r 2 'unsyntax)))
          ((eq? b 92) (%r7-read-character r bad))
          ((<= 48 b 57) (%read-label r bad))
          (else
           (let* ((token (%read-token port 1)) (name (%ascii-downcase token)))
             (cond ((or (string=? name "#t") (string=? name "#true")) #t)
                   ((or (string=? name "#f") (string=? name "#false")) #f)
                   ((and (string=? name "#u8") (eq? (%peek port 0) 40))
                    (let ((l (elements)))
                      (if (every (lambda (x) (and (fixnum? x) (<= 0 x 255))) l)
                          (apply r7:bytevector l)
                          (%syntax-error port start "not a byte in #u8(...)"))))
                   ((%parse-any-number token 10))
                   (else (bad token))))))))

;; #\ then any character, or a name, or x and a number.
(define (%r7-read-character r bad)
  (define port (reader-port r))
  (%take port 2)
  (if (< (%peek port 0) 0) (bad "#\\"))
  (let ((c (read-char port)))
    (if (%at-delimiter? port 0)
        c
        (let* ((rest (%read-token port 0))
               (token (string-append (string c) rest))
               (name (if (reader-fold? r) (%ascii-downcase token) token))
               (named (find (lambda (p) (string=? (cdr p) name)) %character-names)))
          (cond (named (car named))
                ((string=? name "nul") #\nul)
                ((and (memv c '(#\x #\X)) (%hex->char rest)))
                (else (bad (string-append "#\\" token))))))))

;; A string or |symbol|, from its opening quote to its closing one: the bytes.
(define (%read-quoted port)
  (let ((start (%position port)) (mark (%peek port 0)) (out (open-output-string)))
    (%skip! port)
    (let loop ()
      (let ((b (%peek port 0)))
        (cond ((eq? b mark) (%skip! port) (get-output-string out))
              ((eq? b -1) (%syntax-error port start "end of file in the string or symbol that starts here"))
              ((eq? b 92) (%r7-read-escape port out) (loop))
              (else (%skip! port) (%put-byte b out) (loop)))))))

(define (%r7-read-escape port out)
  (define start (%position port))
  (define (bad) (%syntax-error port start "bad escape in string or symbol"))
  (define (skip-spaces) (when (memv (%peek port 0) '(32 9)) (%skip! port) (skip-spaces)))
  (%skip! port)
  (let ((b (%peek port 0)))
    (cond ((assv b '((97 . 7) (98 . 8) (116 . 9) (110 . 10) (114 . 13) (34 . 34) (92 . 92) (124 . 124)))
           => (lambda (e) (%skip! port) (%put-byte (cdr e) out)))
          ((memv b '(120 88))           ; \xHH;
           (%skip! port)
           (let ((c (%hex->char (%take port (%hex-length port)))))
             (if (not (and c (eq? (%peek port 0) 59))) (bad))
             (%skip! port)
             (%put-char c out)))
          (else                         ; a line continues on the next one
           (skip-spaces)
           (if (eq? (%peek port 0) 13) (%skip! port))
           (if (not (eq? (%peek port 0) 10)) (bad))
           (%skip! port)
           (skip-spaces)))))

(define (%hex-length port)              ; number of hexadecimal digits that come next
  (let loop ((k 0)) (if (%digit (max 0 (%peek port k)) 16) (loop (+ k 1)) k)))

;;; ---------------------------------------------------------------- Labels

;; #n=datum or #n#
(define (%read-label r bad)
  (define port (reader-port r))
  (define digits (let loop ((k 1)) (if (<= 48 (%peek port k) 57) (loop (+ k 1)) k)))
  (let* ((n (string->number (substring (%take port digits) 1 digits)))
         (known (assv n (reader-labels r)))
         (b (%peek port 0)))
    (%skip! port)
    (cond ((and (eq? b 35) known) (cdr known))
          ((and (eq? b 61) (not known) (>= (%r7-skip-blanks r) 0))
           (let* ((hole (make-placeholder #f)) (entry (cons n hole)))
             (set-reader-labels! r (cons entry (reader-labels r)))
             (let ((x (%r7-read-datum r)))
               (set-cdr! entry x)
               (%fill-holes! x hole x)
               x)))
          (else (bad (string-append "#" (number->string n) (if (eq? b 35) "# without a definition" "")))))))

;; Replace the placeholder `hole' by `value' everywhere in x.
(define (%fill-holes! x hole value)
  (define seen (make-identities))
  (let walk ((x x))
    (if (and (or (pair? x) (vector? x)) (not (identity-ref seen x #f)))
        (begin
          (identity-set! seen x #t)
          (if (pair? x)
              (begin
                (if (eq? (car x) hole) (set-car! x value) (walk (car x)))
                (if (eq? (cdr x) hole) (set-cdr! x value) (walk (cdr x))))
              (do ((i 0 (+ i 1))) ((= i (vector-length x)))
                (if (eq? (vector-ref x i) hole) (vector-set! x i value) (walk (vector-ref x i)))))))))
