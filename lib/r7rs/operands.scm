;;; operands.scm -- what the procedures of R7RS check, and what they say if it is wrong.
;;;
;;; An error names the procedure that the program has called, and shows the operand that it got; not our own
;;; procedures, nor what a string is made of. So each procedure looks at its operands itself, before a primitive
;;; of the core would fail. That costs nothing: the primitive's check, which comes to the same, is dropped.
;;;
;;; In all these macros who is quoted, or the parameter of a procedure that works for several; and what is checked
;;; is a variable, or else computed twice.

;; %trap makes an error of a pair (name . text): see lib/errors.scm.
(define-macro (%wrong who text a . b)
  `(%trap ,(if (pair? who) (list 'quote (cons (cadr who) text)) (list 'cons who text)) ,a ,(if (pair? b) (car b) #f)))

(define-macro (%chars t who) `(if (text? ,t) (%record-ref ,t 1) (%wrong ,who "not a string" ,t))) ; the field of text
(define-macro (%code c who) `(if (char? ,c) (char->integer ,c) (%wrong ,who "not a character" ,c)))
(define-macro (%vector v who) `(if (vector? ,v) ,v (%wrong ,who "not a vector" ,v)))
(define-macro (%bytes b who) `(if (string? ,b) ,b (%wrong ,who "not a bytevector" ,b)))
(define-macro (%byte x who) `(if (%index? ,x 256) ,x (%wrong ,who "not a byte" ,x)))
(define-macro (%length n who) `(if (%index? ,n 1000000000000000) ,n (%wrong ,who "not a length" ,n)))
(define-macro (%procedure f who) `(if (procedure? ,f) ,f (%wrong ,who "not a procedure" ,f)))
;; Is i an index of x, which has n elements?
(define-macro (%index i n x who) `(if (%index? ,i ,n) ,i (%wrong ,who "not an index of" ,x ,i)))

;; (%with-range who l n (lambda (start end) body ...)): the value of the body with the range given by the
;; optional arguments l, for a sequence of n elements. who is quoted.
(define-macro (%with-range who l n f)
  (let ((start (car (cadr f))) (end (cadr (cadr f))) (range (gensym "range")) (size (gensym "size")))
    `(let* ((,range ,l) (,size ,n) (,start (if (pair? ,range) (car ,range) 0))
            (,end (if (and (pair? ,range) (pair? (cdr ,range))) (cadr ,range) ,size)))
       (if (and (fixnum? ,start) (fixnum? ,end) (<= 0 ,start ,end ,size))
           (begin ,@(cddr f))
           (%wrong ,who "start or end out of range" ,start ,end)))))
