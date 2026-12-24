;; Our primitives in terms of Gambit's, to compile the programs with gsc.
;;
;; The declarations are the ones that match our semantics: a closed program
;; whose primitives are not redefined, with all checks left on. Arithmetic is
;; generic and turns into bignums where ours would report an overflow.
;; Byte strings become u8vectors: Gambit's strings take four bytes per character.

(declare (standard-bindings) (extended-bindings) (block))

(define-macro (byte-ref s i) `(u8vector-ref ,s ,i))
(define-macro (byte-set! s i b) `(u8vector-set! ,s ,i ,b))
(define-macro (make-string n b) `(make-u8vector ,n ,b))
(define-macro (string-length s) `(u8vector-length ,s))
(define-macro (substring s start end) `(subu8vector ,s ,start ,end))

(define-macro (bitwise-or . l) `(bitwise-ior ,@l))
(define-macro (shift-left x n) `(fxwraparithmetic-shift-left ,x ,n))
(define-macro (shift-right x n) `(fxarithmetic-shift-right ,x ,n))
(define-macro (fixnum->flonum x) `(exact->inexact ,x))
(define-macro (flonum->fixnum x) `(inexact->exact (truncate ,x)))
(define-macro (flsqrt x) `(sqrt ,x))
(define-macro (command-line) `(cdr (##command-line)))

(define-macro (define-record name . fields)
  (let ((symbol (lambda parts
                  (string->symbol (apply string-append (map (lambda (p) (if (symbol? p) (symbol->string p) p)) parts))))))
    `(begin
       (define-type ,name ,@fields)
       ,@(map (lambda (f)
                `(define-macro (,(symbol "set-" name "-" f "!") r v)
                   (list ',(symbol name "-" f "-set!") r v)))
              fields))))
