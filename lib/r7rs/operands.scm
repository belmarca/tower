;;; operands.scm -- what the procedures of R7RS check, and what they say if it is wrong.
;;;
;;; An error names the procedure that the program has called, and shows the operand that it got; not our own
;;; procedures, nor what a string is made of. So each procedure looks at its operands itself, before a primitive
;;; of the core would fail. That costs nothing: the primitive's check, which comes to the same, is dropped.
;;;
;;; In all these macros who is quoted, or the parameter of a procedure that works for several; and what is checked
;;; is a variable, or else computed twice.

;; What can be wrong with an operand. %trap gets the number of the text and the name of the procedure: these cost
;; nothing but the code for a call that is never made. See lib/errors.scm.
(define-macro (%texts)
  ''#("not a string" "not a character" "not a symbol" "not a boolean" "not a list" "not a pair" "not a vector" "not a bytevector"
     "not a byte" "not a length" "not an index" "not a procedure" "not an environment" "not an error object" "there is no such part in"
     "so many characters do not fit at" "so many elements do not fit at" "so many bytes do not fit at"
     "not a port" "not an input port" "not an output port"
     "not an open textual input port" "not an open binary input port"
     "not an open textual output port" "not an open binary output port"
     "not a port from open-output-string" "not a port from open-output-bytevector" "this string is constant"))
;; Instead of those in lib/errors.scm: see `r7rs-library' in src/r7rs-compile.scm. (A set! here would be lost: a program
;; gets only the definitions of the library.)
(define %operand-texts (%texts))
(define-macro (%wrong who text a)
  `(%trap ,(or (list-index (lambda (t) (equal? t text)) (vector->list (%texts))) (error "%wrong: this text is not in the list:" text)) ,a ,who))
;; For these, two operands are shown: (%trap 'string-ref s i), (%trap 'substring start end).
(define %more-operand-rules
  '(((two "not an index of") . " string-ref string-set! bytevector-u8-ref bytevector-u8-set! list-ref list-tail list-set! ")
    ((two "start or end out of range")
     . " substring string-copy string-copy! string-fill! string->list string->vector string->utf8 utf8->string vector->list vector->string vector-copy vector-copy! vector-fill! bytevector-copy bytevector-copy! read-bytevector! write-string write-bytevector ")))

(define-macro (%chars t who) `(if (text? ,t) (%record-ref ,t 1) (%wrong ,who "not a string" ,t))) ; the field of text
(define-macro (%code c who) `(if (char? ,c) (char->integer ,c) (%wrong ,who "not a character" ,c)))
(define-macro (%vector v who) `(if (vector? ,v) ,v (%wrong ,who "not a vector" ,v)))
(define-macro (%bytes b who) `(if (string? ,b) ,b (%wrong ,who "not a bytevector" ,b)))
(define-macro (%byte x who) `(if (%index? ,x 256) ,x (%wrong ,who "not a byte" ,x)))
(define-macro (%length n who) `(if (%index? ,n 1000000000000000) ,n (%wrong ,who "not a length" ,n)))
(define-macro (%procedure f who) `(if (procedure? ,f) ,f (%wrong ,who "not a procedure" ,f)))
;; Is i an index of x, which has n elements?
(define-macro (%index i n x who) `(if (%index? ,i ,n) ,i (%trap ,who ,x ,i)))

;; (%with-range who l n (lambda (start end) body ...)): the value of the body with the range given by the
;; optional arguments l, for a sequence of n elements. who is quoted.
(define-macro (%with-range who l n f)
  (let ((start (car (cadr f))) (end (cadr (cadr f))) (range (gensym "range")) (size (gensym "size")))
    `(let* ((,range ,l) (,size ,n) (,start (if (pair? ,range) (car ,range) 0))
            (,end (if (and (pair? ,range) (pair? (cdr ,range))) (cadr ,range) ,size)))
       (if (and (fixnum? ,start) (fixnum? ,end) (<= 0 ,start ,end ,size))
           (begin ,@(cddr f))
           (%trap ,who ,start ,end)))))
