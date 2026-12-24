;;; debug.scm -- looking inside: procedures, stacks, any object.
;;;
;;; The compiler leaves a description of each procedure in the program, and of
;;; the variables in each frame of the stack. Procedures made by `eval-core' have
;;; one too (see eval.scm). A description is a vector:
;;;
;;;     #(name parameters captured position source)
;;;
;;; `captured' are the names of the variables the procedure has captured;
;;; position is "file:line"; source is there if the program was compiled with
;;; --source, or the procedure made by eval.

;;; ---------------------------------------------------------------- Procedures

(define (%description f)                ; or #f
  (let ((parts (%closure-parts f)))
    (let ((e (%evaluated-part parts)))
      (cond (e (evaluated-info e))
            ((vector? (vector-ref parts 0)) (vector-ref parts 0))
            (else #f)))))

(define (%part f i) (let ((d (%description f))) (if d (vector-ref d i) #f)))

(define (procedure-name f)              ; a symbol; #f if it has none
  (let ((parts (%closure-parts f)))
    (if (symbol? (vector-ref parts 0)) (vector-ref parts 0) (%part f 0))))
(define (procedure-parameters f) (%part f 1))
(define (procedure-position f) (%part f 3))
(define (procedure-source f) (%part f 4))

(define (procedure->string f)           ; for example "#<procedure fib math.scm:12>"
  (let ((name (procedure-name f)) (position (procedure-position f)))
    (string-append "#<procedure" (if name (string-append " " (symbol->string name)) "")
                   (if position (string-append " " position) "") ">")))

;; The variables f has captured, with their values: ((name . value) ...)
(define (procedure-captured f)
  (let* ((parts (%closure-parts f)) (info (vector-ref parts 0)) (e (%evaluated-part parts)))
    (cond (e '())
          ((vector? info)
           (let loop ((names (vector-ref info 2)) (i 1))
             (if (null? names) '()
                 (cons (cons (car names) (vector-ref parts i)) (loop (cdr names) (+ i 1))))))
          (else '()))))

;; Among the parts of a closure or the variables of a frame, the one that eval
;; left to be found here, if any.
(define (%evaluated-part parts)
  (let loop ((i 1))
    (cond ((>= i (vector-length parts)) #f)
          ((evaluated? (vector-ref parts i)) (vector-ref parts i))
          (else (loop (+ i 1))))))

;;; ---------------------------------------------------------------- Stacks

;; A frame: a procedure waiting for a call to return. variables is a list
;; ((name . value) ...) of those it still needs.
(define-record frame info variables)
(define (frame-name f) (vector-ref (frame-info f) 0))
(define (frame-position f) (vector-ref (frame-info f) 3))

;; The frames of a continuation made by call/cc, innermost first.
(define (continuation-frames k)
  (let ((parts (%closure-parts k)))
    (if (eq? (vector-ref parts 0) 'continuation) (%frames-of (vector-ref parts 1)) '())))

(define (%frames-of k)                  ; k: the object with the stack
  (define (frames k i previous)         ; previous: environment of the last interpreted frame
    (let ((f (%stack-frame k i)))
      (cond ((not f) '())
            ((eq? (vector-ref f 1) #t) (frames (vector-ref f 3) (vector-ref f 4) previous))
            ((not (vector-ref f 0)) (frames k (vector-ref f 2) previous))
            ((%frame-environment f)
             ;; The interpreter has several frames for one of the program.
             => (lambda (e)
                  (let ((rest (frames k (vector-ref f 2) e)))
                    (if (eq? e previous) rest
                        (cons (make-frame (evaluated-info (car e)) (%evaluated-variables e f)) rest)))))
            ((%interpreter? (vector-ref f 0)) (frames k (vector-ref f 2) previous))
            (else
             (cons (make-frame (vector-ref f 0)
                               (let loop ((names (vector-ref f 1)) (i 3))
                                 (if (null? names) '()
                                     (cons (cons (car names) (vector-ref f i)) (loop (cdr names) (+ i 1))))))
                   (frames k (vector-ref f 2) #f))))))
  (frames k 0 #f))

(define (%interpreter? info)
  (let ((position (vector-ref info 3))) (if position (string-prefix? "lib/eval.scm" position) #f)))

;; If f is a frame of the interpreter, the part of its environment that starts
;; with the description of the procedure being interpreted.
(define (%frame-environment f)
  (if (%interpreter? (vector-ref f 0))
      (let loop ((i 3))
        (if (< i (vector-length f)) (or (%find-evaluated (vector-ref f i)) (loop (+ i 1))) #f))
      #f))
(define (%find-evaluated e)
  (cond ((not (pair? e)) #f) ((evaluated? (car e)) e) (else (%find-evaluated (cdr e)))))

;; The parameters are the values just before the description.
(define (%evaluated-variables e f)
  (let ((names (%parameter-names (vector-ref (evaluated-info (car e)) 1))))
    (let loop ((i 3))
      (let ((env (vector-ref f i)))
        (if (and (pair? env) (eq? (%find-evaluated env) e))
            (let ((n (- (length env) (length e) (length names))))
              (if (< n 0) '() (map cons names (reverse (list-head (list-tail env n) (length names))))))
            (loop (+ i 1)))))))
(define (%parameter-names p) (cond ((pair? p) (cons (car p) (%parameter-names (cdr p)))) ((null? p) '()) (else (list p))))

;;; ---------------------------------------------------------------- Showing

;; x as text of at most n characters
(define (%brief x n)
  (let ((s (with-output-to-string (lambda () (write-limited x (current-output) 3 8)))))
    (if (> (string-length s) n) (string-append (substring s 0 (- n 3)) "...") s)))

(define (%show-frame i f port)
  (write-string (string-append "  " (number->string i) " in " (symbol->string (or (frame-name f) 'lambda))) port)
  (if (frame-position f) (write-string (string-append " (" (frame-position f) ")") port))
  (let loop ((l (frame-variables f)) (separator ": "))
    (if (pair? l)
        (begin (write-string (string-append separator (symbol->string (caar l)) " = " (%brief (cdar l) 60)) port)
               (loop (cdr l) ", "))))
  (newline port))

(define (show-frames frames port)
  (let loop ((l frames) (i 0))
    (cond ((null? l) #f)
          ((and (>= i 12) (pair? (cdr l)))
           (write-string (string-append "  ... and " (number->string (length l)) " more\n") port))
          (else (%show-frame i (car l) port) (loop (cdr l) (+ i 1))))))

;; The frames of k, without those of the machinery that signals and handles errors,
;; and of whoever started the program (src/run.scm).
(define (error-frames k)
  (let loop ((l (continuation-frames k)))
    (cond ((or (null? l) (%frame-from? (car l) '("src/run.scm"))) '())
          ((%frame-from? (car l) '("lib/errors.scm" "lib/dynamic.scm" "lib/debug.scm" "lib/interrupt.scm")) (loop (cdr l)))
          (else (cons (car l) (loop (cdr l)))))))

(define (%frame-from? f files)
  (let ((position (frame-position f)))
    (and position (any (lambda (file) (string-prefix? file position)) files))))

;; Show where we are.
(define (backtrace) (show-frames (call/cc error-frames) (current-output)))

;; Everything there is to know about x.
(define (describe x)
  (define (field name value) (print "  " name " = " (%brief value 100)))
  (cond ((procedure? x)
         (print "procedure " (or (procedure-name x) "without a name")
                (if (procedure-parameters x) (string-append " " (%brief (procedure-parameters x) 60)) "")
                (if (procedure-position x) (string-append ", from " (procedure-position x)) ""))
         (for-each (lambda (v) (field (car v) (cdr v))) (procedure-captured x))
         (if (procedure-source x) (begin (write (procedure-source x)) (newline))))
        ((record? x)
         (let ((type (%record-ref x 0)))
           (print "record " (if (record? type) (%record-ref type 1) type))
           (if (record? type)
               (let loop ((names (%record-ref type 2)) (i 1))
                 (if (pair? names) (begin (field (car names) (%record-ref x i)) (loop (cdr names) (+ i 1))))))))
        ((pair? x)
         (print (if (list? x) (string-append "list of " (number->string (length x))) "pair") ": " (%brief x 200)))
        ((vector? x)
         (print "vector of " (vector-length x))
         (let loop ((i 0)) (if (and (< i (vector-length x)) (< i 10)) (begin (field i (vector-ref x i)) (loop (+ i 1))))))
        ((string? x) (print "string of " (string-length x) " bytes: " (%brief x 200)))
        ((symbol? x)
         (print "symbol " x)
         (if (symbol-bound? x) (begin (write-string "its value: ") (describe (symbol-value x)))))
        (else
         (print (cond ((fixnum? x) "fixnum ") ((flonum? x) "flonum ") ((char? x) "character ") ((boolean? x) "boolean ")
                      (else (%kind-of-other x)))
                (%brief x 100)))))

;; For exact numbers: see lib/exact.scm.
(define (%kind-of-other x) "constant ")

;;; ---------------------------------------------------------------- Pretty printing

;; Write x on several lines if it is wider than 80 columns. How to lay out a form is
;; given by (style x): (n . indent) if the first n operands stay on the line of
;; the head, and others go below, indented; #f to align all operands.
(define (pretty-print x . options)       ; port, style
  (define port (if (pair? options) (car options) (current-output)))
  (define style (if (and (pair? options) (pair? (cdr options))) (cadr options) %source-style))
  (define (put s) (write-string s port))
  (define (text x) (let ((p (open-output-string))) (write x p) (get-output-string p)))
  ;; Write x at this column, followed by `closing' parentheses.
  (define (item x column closing)
    (let ((s (text x)))
      (cond ((or (not (pair? x)) (<= (+ column (string-length s) closing) 80)) (put s))
            ((and (eq? (car x) 'quote) (pair? (cdr x)) (null? (cddr x)))
             (put "'") (item (cadr x) (+ column 1) closing))
            (else
             (put "(")
             (let ((rule (and (symbol? (car x)) (style x))) (head (text (car x))))
               (cond (rule
                      (put head)
                      (operands (cdr x) (car rule) (+ column (string-length head) 2) (+ column (cdr rule)) closing))
                     ((and (symbol? (car x)) (pair? (cdr x)) (< (string-length head) 20))
                      (let ((below (+ column (string-length head) 2)))
                        (put head) (put " ") (item (cadr x) below 0) (below-each (cddr x) below closing)))
                     (else (item (car x) (+ column 1) 0) (below-each (cdr x) (+ column 1) closing))))
             (put ")")))))
  (define (operands l n column indent closing)
    (if (and (> n 0) (pair? l))
        (begin (put " ")
               (item (car l) column (if (pair? (cdr l)) 0 (+ closing 1)))
               (operands (cdr l) (- n 1) (+ column (string-length (text (car l))) 1) indent closing))
        (below-each l indent closing)))
  (define (below-each l column closing)
    (cond ((pair? l)
           (put "\n") (put (make-string column 32))
           (item (car l) column (if (pair? (cdr l)) 0 (+ closing 1)))
           (below-each (cdr l) column closing))
          ((not (null? l)) (put " . ") (put (text l)))))
  (item x 0 0)
  (put "\n"))

(define (%source-style x)
  (case (car x)
    ((define lambda when unless define-macro define-record match case let* letrec with-handler) '(1 . 2))
    ((let) (if (and (pair? (cdr x)) (symbol? (cadr x))) '(2 . 2) '(1 . 2)))
    ((begin) '(0 . 2))
    ((if) '(1 . 4))
    (else #f)))
