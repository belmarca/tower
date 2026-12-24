;;; ports.scm -- ports.
;;;
;;; A port of R7RS is a record around one of the core (lib/output.scm,
;;; lib/input.scm), which has the buffer and knows about UTF-8. We add what is
;;; textual or binary, open or closed, and the current ports as parameters.

(define-record port
  core                                  ; an input-port or output-port of the core
  textual?
  open?
  reader)                               ; the state of `read' (read.scm), once it has been used

(define (%make-port core textual?) (make-port core textual? #t #f))

(define %stdin (%make-port stdin #t))
(define %stdout (%make-port stdout #t))
(define %stderr (%make-port stderr #t))

(define r7:current-input-port (make-parameter %stdin))
(define r7:current-output-port (make-parameter %stdout))
(define r7:current-error-port (make-parameter %stderr))

(define (r7:port? x) (port? x))
(define (r7:input-port? x) (and (port? x) (input-port? (port-core x))))
(define (r7:output-port? x) (and (port? x) (output-port? (port-core x))))
(define (r7:textual-port? x) (and (port? x) (port-textual? x)))
(define (r7:binary-port? x) (and (port? x) (not (port-textual? x))))
(define (r7:input-port-open? p) (if (r7:input-port? p) (port-open? p) (%trap 'input-port-open? p #f)))
(define (r7:output-port-open? p) (if (r7:output-port? p) (port-open? p) (%trap 'output-port-open? p #f)))

;; The core port of the optional argument l, by default the current port, after
;; checking that it is what operation `who' needs.
(define (%input l textual? who)
  (let ((p (if (pair? l) (car l) (r7:current-input-port))))
    (if (and (r7:input-port? p) (eq? (port-textual? p) textual?) (port-open? p))
        (port-core p)
        (%trap who p #f))))
(define (%output l textual? who)
  (let ((p (if (pair? l) (car l) (r7:current-output-port))))
    (if (and (r7:output-port? p) (eq? (port-textual? p) textual?) (port-open? p))
        (port-core p)
        (%trap who p #f))))

;;; ---------------------------------------------------------------- Files

(define (%file-error message path) (r7:raise (make-condition 'file message (list path))))

(define (%open-file path mode)          ; -> file descriptor
  (let ((fd (%open (text->utf8 path) mode)))
    (if (< fd 0) (%file-error (if (= mode 0) "cannot open file:" "cannot write file:") path) fd)))

(define (%open-input-port path textual?)
  (%make-port (%make-input (text->utf8 path) (%open-file path 0) (make-string 4096 0) 0) textual?))
(define (%open-output-port path textual?) (%make-port (%open-fd (%open-file path 1)) textual?))

(define (r7:open-input-file path) (%open-input-port path #t))
(define (r7:open-binary-input-file path) (%open-input-port path #f))
(define (r7:open-output-file path) (%open-output-port path #t))
(define (r7:open-binary-output-file path) (%open-output-port path #f))

(define (r7:close-port p)
  (check-arg port? p 'close-port)
  (when (port-open? p)
    (set-port-open?! p #f)
    (close-port (port-core p))))
(define (r7:close-input-port p) (r7:close-port (check-arg r7:input-port? p 'close-input-port)))
(define (r7:close-output-port p) (r7:close-port (check-arg r7:output-port? p 'close-output-port)))

(define (r7:call-with-port p f)
  (let ((result (f p)))
    (r7:close-port p)
    result))
(define (r7:call-with-input-file path f) (r7:call-with-port (r7:open-input-file path) f))
(define (r7:call-with-output-file path f) (r7:call-with-port (r7:open-output-file path) f))
(define (r7:with-input-from-file path thunk)
  (r7:call-with-input-file path
    (lambda (p) (%parameterize (list (cons r7:current-input-port p)) thunk))))
(define (r7:with-output-to-file path thunk)
  (r7:call-with-output-file path
    (lambda (p) (%parameterize (list (cons r7:current-output-port p)) thunk))))

;; What cannot be read for another reason than not being there does exist.
(define (r7:file-exists? path)
  (let ((fd (%open (text->utf8 path) 0)))
    (if (>= fd 0) (%close fd))
    (not (memv fd '(-2 -20)))))         ; ENOENT, ENOTDIR
(define (r7:delete-file path)
  (if (< (%unlink (text->utf8 path)) 0) (%file-error "cannot delete file:" path)))

;;; ---------------------------------------------------------------- Strings and bytevectors

(define (r7:open-input-string t) (%make-port (open-input-string (text->utf8 t)) #t))
;; Those of the core have no mutex. Here several threads may well write to one, as
;; their current port.
(define (%open-accumulator textual?) (%make-port (make-output-port #f (make-string 64 0) 0 (new-mutex)) textual?))
(define (r7:open-output-string) (%open-accumulator #t))
(define (r7:get-output-string p) (utf8->text (%accumulated p #t 'get-output-string)))
(define (r7:open-input-bytevector b)
  (%make-port (open-input-string (check-arg string? b 'open-input-bytevector)) #f))
(define (r7:open-output-bytevector) (%open-accumulator #f))
(define (r7:get-output-bytevector p) (%accumulated p #f 'get-output-bytevector))

(define (%accumulated p textual? who)
  (if (and (r7:output-port? p) (eq? (port-textual? p) textual?) (not (output-port-fd (port-core p))))
      (get-output-string (port-core p))
      (%trap who p #f)))

;;; ---------------------------------------------------------------- Input

(define (r7:read-char . p) (read-char (%input p #t 'read-char)))
(define (r7:peek-char . p) (peek-char (%input p #t 'peek-char)))
(define (r7:read-u8 . p) (read-byte (%input p #f 'read-u8)))
(define (r7:peek-u8 . p) (peek-byte (%input p #f 'peek-u8)))

(define (r7:char-ready? . p) (%input-ready? (%input p #t 'char-ready?)))
(define (r7:u8-ready? . p) (%input-ready? (%input p #f 'u8-ready?)))
(define (%input-ready? port)
  (or (< (input-port-pos port) (input-port-end port))
      (not (input-port-fd port))
      (%ready? (input-port-fd port))))

(define (r7:read-line . p)
  (let ((line (read-line (%input p #t 'read-line))))
    (if (eof-object? line) line (utf8->text line))))

(define (r7:read-string k . p)
  (let ((port (%input p #t 'read-string)))
    (let loop ((k k) (l '()))
      (let ((c (if (> k 0) (read-char port) (eof-object))))
        (cond ((char? c) (loop (- k 1) (cons c l)))
              ((and (null? l) (> k 0)) c)
              (else (%list->text (reverse l))))))))

(define (r7:read-bytevector k . p)
  (let* ((b (make-string k 0)) (n (r7:read-bytevector! b (if (pair? p) (car p) (r7:current-input-port)))))
    (if (eof-object? n) n (substring b 0 n))))

(define (r7:read-bytevector! b . more)
  (let ((port (%input more #f 'read-bytevector!)))
    (%with-range 'read-bytevector! (if (pair? more) (cdr more) '()) (string-length b)
      (lambda (start end)
        (let loop ((i start))
          (let ((x (if (< i end) (read-byte port) (eof-object))))
            (cond ((fixnum? x) (byte-set! b i x) (loop (+ i 1)))
                  ((and (= i start) (< start end)) x)
                  (else (- i start)))))))))

;;; ---------------------------------------------------------------- Output

(define (r7:newline . p) (newline (%output p #t 'newline)))
(define (r7:write-char c . p) (write-char c (%output p #t 'write-char)))
(define (r7:write-u8 b . p) (write-byte (check-arg fixnum? b 'write-u8) (%output p #f 'write-u8)))

(define (r7:write-string t . more)
  (let ((port (%output more #t 'write-string)))
    (%with-range 'write-string (if (pair? more) (cdr more) '()) (%text-length t)
      (lambda (start end) (write-string (%text-range->utf8 t start end) port)))))

(define (r7:write-bytevector b . more)
  (let ((port (%output more #f 'write-bytevector)))
    (%with-range 'write-bytevector (if (pair? more) (cdr more) '()) (string-length b)
      (lambda (start end) (write-string (substring b start end) port)))))

(define (r7:flush-output-port . p)
  (let ((p (if (pair? p) (car p) (r7:current-output-port))))
    (flush-output (%output (list p) (port-textual? p) 'flush-output-port))))
