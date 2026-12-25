;;; wrappers.scm -- primitives as procedures.
;;;
;;; In operator position the compiler emits code for (+ a b) directly. These
;;; are the procedures to use when + is passed around as a value. (Inside them,
;;; the operators are the primitives.) Those that take a fixed number of
;;; arguments are made by the compiler: see src/compile.scm.

(define-macro (%define-chain op)
  `(define-wrapper ,op
     (case-lambda
       ((a b) (,op a b))
       ((a b . l)
        (let loop ((a a) (b b) (l l))
          (if (,op a b) (if (null? l) #t (loop b (car l) (cdr l))) #f))))))
(%define-chain =)
(%define-chain <)
(%define-chain >)
(%define-chain <=)
(%define-chain >=)

(define-macro (%define-fold op unit)
  `(define-wrapper ,op
     (case-lambda
       ((a b) (,op a b))
       (l (let loop ((acc ,unit) (l l))
            (if (null? l) acc (loop (,op acc (car l)) (cdr l))))))))
(%define-fold + 0)
(%define-fold * 1)
(%define-fold bitwise-and -1)
(%define-fold bitwise-or 0)
(%define-fold bitwise-xor 0)

(define-macro (%define-reduce op)
  `(define-wrapper ,op
     (case-lambda
       ((a b) (,op a b))
       ((a) (,op a))
       ((a . l)
        (let loop ((acc a) (l l))
          (if (null? l) acc (loop (,op acc (car l)) (cdr l))))))))
(%define-reduce -)
(%define-reduce /)

(define-wrapper (vector . l) (list->vector l))

(define-wrapper (%record type . l)
  (let ((r (%make-record type (length l))))
    (let loop ((i 1) (l l))
      (if (null? l) r (begin (%record-set! r i (car l)) (loop (+ i 1) (cdr l)))))))
