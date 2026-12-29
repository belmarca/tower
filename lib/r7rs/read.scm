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
  (let ((b (%r7-skip-blanks r))) (if (< b 0) (eof-object) (%r7-read-datum r b))))

;; A constant of the program that cannot be static data (src/r7rs-compile.scm).
(define (%read-literal s) (%read-next (make-reader (open-input-string s) #f #f '())))

;;; ---------------------------------------------------------------- Blanks

;; Skip whitespace and comments. Return the byte that comes next, or -1.
(define (%r7-skip-blanks r)
  (let* ((port (reader-port r)) (b (or (%skip-spaces! port) (%peek port 0))) (next (if (eq? b 35) (%peek port 1) 0)))
    (define (again) (%r7-skip-blanks r))
    (cond ((eq? b 59) (%skip-comment-line port) (again))
          ((%blank? b) (again))         ; after a refill
          ((eq? next 124) (%skip-block port) (again))
          ((eq? next 59)
           (let ((start (%position port)))
             (%advance! port 2)
             (let ((b (%r7-skip-blanks r)))
               (if (< b 0) (%syntax-error port start "nothing after #;"))
               (%r7-read-datum r b))
             (again)))
          ((eq? next 33) (%read-directive r) (again))
          (else b))))

;; 7.1.1: a comment ends at a newline, a return, or both. The core knows newlines only.
(define (%skip-comment-line port)
  (let* ((n (%line-length port 0)) (pos (input-port-pos port)) (return (%find-byte (input-port-buffer port) 13 pos (+ pos n)))) ; %line-length can move the buffer
    (%advance! port (if return (- return pos) n))))

(define (%read-directive r)
  (let* ((port (reader-port r)) (start (%position port)))
    (if (and (equal? start '(1 . 1)) (memv (%peek port 2) '(47 32))) ; #!/bin/... for scripts
        (%skip-line port)
        (let ((token (%read-token port 2)))
          (cond ((string=? token "#!fold-case") (set-reader-fold?! r #t))
                ((string=? token "#!no-fold-case") (set-reader-fold?! r #f))
                (else (%syntax-error port start (string-append "unknown directive: " token))))))))

;;; ---------------------------------------------------------------- Data

;; There are no blanks before the datum, and b is its first byte.
(define (%r7-read-datum r b)
  (let ((port (reader-port r)))
    (case b
      ((40) (%r7-read-list r 41))
      ((91) (%r7-read-list r 93))
      ((39) (%r7-read-prefixed r 1 'quote))
      ((96) (%r7-read-prefixed r 1 'quasiquote))
      ((44)
       (if (eq? (%peek port 1) 64)
           (%r7-read-prefixed r 2 'unquote-splicing)
           (%r7-read-prefixed r 1 'unquote)))
      ((34) (%bytes->text (%read-quoted port 34 %in-string)))
      ((124) (%make-symbol r (%read-quoted port 124 %in-symbol)))
      ((35) (%r7-read-hash r))
      ((41) (%syntax-error port (%position port) "unexpected )"))
      ((93) (%syntax-error port (%position port) "unexpected ]"))
      ((43 45 46 48 49 50 51 52 53 54 55 56 57) (%read-number-or-symbol r b)) ; + - . and digits
      (else (%read-symbol r (%token-size port))))))

;; In bytes. The first one belongs to it, whatever it is.
(define (%token-size port) (or (%before port 1 %delimiter %byte-classes) (%span port 1 %delimiter)))

;; A short number is read where it stands, in the buffer.
(define (%read-number-or-symbol r b)
  (let* ((port (reader-port r)) (size (%token-size port)) (pos (input-port-pos port)) ; %token-size can move the buffer
         (short (%parse-short (input-port-buffer port) pos (+ pos size))))
    (cond (short (%advance! port size) short)
          ((not (eq? size 1)) (let ((token (%take port size))) (or (%parse-any-number token 10) (%make-symbol r token))))
          ((eq? b 46) (%syntax-error port (%position port) "unexpected ."))
          (else (%read-symbol r 1)))))

;; The next token, of this size. Nearly always there is such a symbol already, and it needs no new string.
(define (%read-symbol r size)
  (let* ((port (reader-port r)) (pos (input-port-pos port)))
    (if (reader-fold? r) (%make-symbol r (%take port size))
        (let ((symbol (%substring->symbol (input-port-buffer port) pos (+ pos size))))
          (%advance! port size)
          symbol))))
(define (%make-symbol r name)
  (string->symbol (if (reader-fold? r) (text->utf8 (r7:string-foldcase (utf8->text name))) name)))

;; 'x and the like: k is the length of the prefix.
(define (%r7-read-prefixed r k name)
  (let* ((port (reader-port r)) (note (reader-note r)) (start (%position port)))
    (%advance! port k)
    (let ((b (%r7-skip-blanks r)))
      (if (< b 0) (%syntax-error port start "nothing after this prefix"))
      (let* ((line (input-port-line port)) (last (cons (%r7-read-datum r b) '())) (form (cons name last)))
        (when note (note last line) (note form (car start)))
        form))))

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
             (set-cdr! last (%r7-read-datum r (next)))
             (if (not (eq? (next) close))
                 (%syntax-error port (%position port) "expected the end of the list")))
            (else
             (let* ((line (if (eq? last head) (car start) (input-port-line port)))
                    (pair (cons (%r7-read-datum r b) '())))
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
          ((and (or (eq? b 116) (eq? b 102)) (%at-delimiter? port 2)) (%advance! port 2) (eq? b 116)) ; #t #f
          (else
           (let* ((token (%read-token port 1)) (name (%ascii-downcase token)))
             (cond ((or (string=? name "#t") (string=? name "#true")) #t) ; #T, too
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
  (%advance! port 2)
  (if (< (%peek port 0) 0) (bad "#\\"))
  (let ((c (or (%take-char! port) (read-char port))))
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

;; A string or |symbol|, from its opening mark to the same at its end: the bytes, which nobody else has.
;; class: the bytes that are not just copied.
(define (%read-quoted port mark class)
  (define start (%position port))
  (define (size) (or (%before port 0 class %byte-classes) (%span port 0 class))) ; of what is copied
  (define (finish s) (%skip! port) s)
  (%skip! port)
  (let ((n (size)))
    (if (eq? (%peek port n) mark)
        (finish (%take port n))         ; so are most
        (let ((out (open-output-string)))
          (let loop ((n n))
            (let* ((b (%peek port n)) (pos (input-port-pos port))) ; in this order: %peek can move the buffer
              (%put-substring (input-port-buffer port) pos (+ pos n) out)
              (%advance! port n)
              (cond ((eq? b mark) (finish (get-output-string out)))
                    ((eq? b -1) (%syntax-error port start "end of file in the string or symbol that starts here"))
                    ((eq? b 92) (%r7-read-escape port out) (loop (size)))
                    (else (%skip-line-end port) (%put-byte 10 out) (loop (size)))))))))) ; a newline, whatever it is here
(define (%skip-line-end port)           ; LF, CR or both
  (if (and (eq? (%peek port 0) 13) (eq? (%peek port 1) 10)) (%skip! port))
  (%skip! port))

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
           (if (not (memv (%peek port 0) '(10 13))) (bad))
           (%skip-line-end port)
           (skip-spaces)))))

(define (%hex-length port)              ; number of hexadecimal digits that come next
  (let loop ((k 0)) (if (%digit (max 0 (%peek port k)) 16) (loop (+ k 1)) k)))

;;; ---------------------------------------------------------------- Labels

;; #n=datum or #n#. Has any been read? Then the compiler looks for shared parts of constants: `literal' in src/r7rs-compile.scm.
(define %labels-read? #f)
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
             (set! %labels-read? #t)
             (set-reader-labels! r (cons entry (reader-labels r)))
             (let ((x (%r7-read-datum r (%peek port 0))))
               (if (eq? x hole) (bad (string-append "#" (number->string n) "= stands for itself")))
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
