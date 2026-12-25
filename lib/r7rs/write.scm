;;; write.scm -- from data to text.
;;;
;;; `write' and `display' label the pairs and vectors that belong to cycles, as
;;; in #0=(a . #0#), and `write-shared' all those met twice. Finding them takes
;;; a table of objects, so we first check that the datum is not simply a small tree.

(define (r7:write x . l) (%write-datum x (%output (if (pair? l) (car l) (%current-output)) #t 'write) #t))
(define (r7:display x . l) (%write-datum x (%output (if (pair? l) (car l) (%current-output)) #t 'display) #f))
(define (r7:write-shared x . l)
  (%write-labelled x (%output (if (pair? l) (car l) (%current-output)) #t 'write-shared) #t (%find-labels x #t)))
(define (r7:write-simple x . l)
  (%write-labelled x (%output (if (pair? l) (car l) (%current-output)) #t 'write-simple) #t #f))

(define (%write-datum x port slashify?)
  (%write-labelled x port slashify? (if (> (%steps-left x 10000) 0) #f (%find-labels x #f))))

(define (%write-labelled x port slashify? labels)
  (%claim-port port)
  (%print-datum x port slashify? labels)
  (%done port))

;;; ---------------------------------------------------------------- Labels

;; n minus the number of pairs and vectors in x, seen as a tree, or 0 if there
;; are too many.
(define (%steps-left x n)
  (cond ((= n 0) 0)
        ((pair? x) (%steps-left (cdr x) (%steps-left (car x) (- n 1))))
        ((vector? x)
         (let loop ((i 0) (n (- n 1)))
           (if (= i (vector-length x)) n (loop (+ i 1) (%steps-left (vector-ref x i) n)))))
        (else n)))

;; A table where the objects to label have the value `label'; or #f if there are
;; none. With `shared?', these are all the objects met more than once, otherwise
;; only those met again inside of themselves.
(define (%find-labels x shared?)
  (define table (make-identities))
  (define found? #f)
  (define (walk x)
    (if (or (pair? x) (vector? x))
        (let ((state (identity-ref table x #f)))
          (cond ((not state)
                 (identity-set! table x 'open)
                 (if (pair? x)
                     (begin (walk (car x)) (walk (cdr x)))
                     (vector-for-each walk x))
                 (if (eq? (identity-ref table x #f) 'open) (identity-set! table x 'done)))
                ((or shared? (eq? state 'open))
                 (identity-set! table x 'label)
                 (set! found? #t))))))
  (walk x)
  (if found? table #f))

;;; ---------------------------------------------------------------- Printer

;; labels: #f, or the table made by %find-labels. When we print an object to
;; label for the first time, its value becomes its number.
(define (%print-datum x port slashify? labels)
  (define next-label 0)
  (define (put s) (%put-string s port))
  (define (labelled? x)
    (and labels (not (memq (identity-ref labels x 'done) '(open done)))))

  ;; Print the label of x. Is that all there is to print?
  (define (print-label x)
    (let ((label (if (labelled? x) (identity-ref labels x #f) #f)))
      (put (if label "#" ""))
      (cond ((fixnum? label) (put (%fixnum->string label 10)) (put "#") #t)
            (label
             (identity-set! labels x next-label)
             (put (%fixnum->string next-label 10))
             (put "=")
             (set! next-label (+ next-label 1))
             #f)
            (else #f))))

  (define (print x)
    (cond ((text? x) (if slashify? (%write-text x port) (put (text->utf8 x))))
          ((symbol? x) (if slashify? (%write-symbol x port) (put (symbol-name x))))
          ((char? x) (if slashify? (%write-character x port) (%put-char x port)))
          ((exact:number? x) (put (exact:number->string x)))
          ((pair? x) (if (not (print-label x)) (print-pair x)))
          ((vector? x)
           (when (not (print-label x))
             (put "#(")
             (vector-for-each (separated print) x)
             (put ")")))
          ((string? x)
           (put "#u8(")
           (let ((print-byte (separated print)))
             (do ((i 0 (+ i 1))) ((= i (string-length x))) (print-byte (byte-ref x i))))
           (put ")"))
          ((multiple? x) (for-each (separated print) (multiple-values x)))
          ((%complex? x) (put (%complex-arithmetic 'number->string x 10)))
          ((condition? x) (put "#<error ") (print (r7:error-object-message x)) (put ">"))
          ((record? x) (print-record x))
          (else (%print x port slashify? 1 1)))) ; constants and procedures: as in the core

  ;; f, with a space before each call but the first
  (define (separated f)
    (let ((first? #t))
      (lambda (x) (if first? (set! first? #f) (put " ")) (f x))))

  (define (print-pair x)
    (let ((prefix (and (pair? (cdr x)) (not (labelled? (cdr x))) (%abbreviation x))))
      (cond (prefix (put prefix) (print (cadr x)))
            (else
             (put "(")
             (print (car x))
             (let loop ((x (cdr x)))
               (cond ((null? x))
                     ((and (pair? x) (not (labelled? x))) (put " ") (print (car x)) (loop (cdr x)))
                     (else (put " . ") (print x))))
             (put ")")))))

  ;; #<point x: 1 y: ...>. What is inside is only shown if it is simple, as
  ;; records are often part of cycles.
  (define (print-record r)
    (let ((type (%record-ref r 0)) (short (%library-form (if (port? r) (port-core r) r))))
      (put "#<")
      (cond
        (short (put short))
        ((%type-descriptor? type)
         (put (symbol-name (%record-ref type 1)))
         (let loop ((fields (%record-ref type 2)) (i 1))
           (when (pair? fields)
             (put " ") (put (symbol-name (car fields))) (put ": ")
             (let ((v (%record-ref r i)))
               (if (or (pair? v) (vector? v) (string? v) (and (record? v) (not (text? v)) (not (r7:number? v))))
                   (put "...")
                   (print v)))
             (loop (cdr fields) (+ i 1)))))
        (else (put "record type")))
      (put ">")))
  (print x))

;;; ---------------------------------------------------------------- For debuggers

;; In place of the core's %brief (lib/debug.scm): how values look in backtraces.
(define (%brief x n)
  (let ((port (open-output-string)))
    (%print-datum (%shortened x 3 8) port #t #f)
    (let ((s (utf8->text (get-output-string port))))
      (text->utf8 (if (> (r7:string-length s) n) (r7:string-append (r7:substring s 0 (- n 3)) (utf8->text "...")) s)))))

;; A copy of x, with ... for what is deeper or longer.
(define (%shortened x depth length)
  (define (elements l n)
    (cond ((and (= n 0) (pair? l)) '(...))
          ((pair? l) (cons (%shortened (car l) (- depth 1) length) (elements (cdr l) (- n 1))))
          ((null? l) '())
          (else (%shortened l (- depth 1) length))))
  (cond ((not (or (pair? x) (vector? x))) x)
        ((= depth 0) '...)
        ((pair? x) (elements x length))
        (else
         (let ((n (min length (vector-length x))))
           (list->vector (append (map (lambda (i) (%shortened (vector-ref x i) (- depth 1) length)) (iota n))
                                 (if (< n (vector-length x)) '(...) '())))))))

;;; ---------------------------------------------------------------- Literals

(define %character-names
  '((#\space . "space") (#\newline . "newline") (#\tab . "tab") (#\return . "return") (#\nul . "null")
    (#\x7 . "alarm") (#\x8 . "backspace") (#\x7F . "delete") (#\x1B . "escape")))

(define (%write-character c port)
  (%put-string "#\\" port)
  (let ((name (assq c %character-names)))
    (cond (name (%put-string (cdr name) port))
          ((< (char->integer c) 32)
           (%put-string "x" port)
           (%put-string (%fixnum->string (char->integer c) 16) port))
          (else (%put-char c port)))))

(define (%write-text t port) (%write-quoted (text->utf8 t) 34 port))

;; The bytes s between two quotes, which are the byte `mark'.
(define (%write-quoted s mark port)
  (%put-byte mark port)
  (do ((i 0 (+ i 1))) ((= i (string-length s)))
    (let ((b (byte-ref s i)))
      (cond ((or (eq? b mark) (eq? b 92)) (%put-byte 92 port) (%put-byte b port))
            ((and (<= 32 b) (not (eq? b 127))) (%put-byte b port))
            ((assv b '((7 . "\\a") (8 . "\\b") (9 . "\\t") (10 . "\\n") (13 . "\\r")))
             => (lambda (e) (%put-string (cdr e) port)))
            (else (%put-string (string-append "\\x" (%fixnum->string b 16) ";") port)))))
  (%put-byte mark port))

(define (%write-symbol s port)
  (let ((name (symbol-name s)))
    (if (%plain-symbol? name) (%put-string name port) (%write-quoted name 124 port))))

;; Would the reader take these bytes for a symbol, without bars around them? What is not ASCII has bars: 6.13.3.
(define (%plain-symbol? name)
  (define (plain? b) (and (< 32 b 127) (not (memv b '(34 39 40 41 44 59 91 92 93 96 124)))))
  (let ((n (string-length name)))
    (and (> n 0)
         (not (eq? (byte-ref name 0) 35))
         (not (string=? name "."))
         (let loop ((i 0)) (or (= i n) (and (plain? (byte-ref name i)) (loop (+ i 1)))))
         ;; Only what starts like a number can be one.
         (not (and (memv (byte-ref name 0) '(43 45 46 48 49 50 51 52 53 54 55 56 57)) (%number-syntax? name))))))
