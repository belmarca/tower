;;; (scheme base) for Chez Scheme, as far as these programs use it. What is not defined below is Chez's own.
(library (scheme base)
  (export
    define define-values define-syntax lambda if quote quasiquote unquote unquote-splicing set! let let* letrec letrec* let-values
    let*-values begin and or cond case when unless do => else ... _ syntax-rules parameterize guard import define-record-type
    eq? eqv? equal? not boolean? procedure? apply map for-each call/cc call-with-current-continuation values
    call-with-values dynamic-wind make-parameter with-exception-handler raise raise-continuable error
    number? complex? real? rational? integer? exact? inexact? exact inexact = < > <= >= zero? positive? negative? odd? even?
    + - * / abs quotient remainder modulo gcd lcm max min floor ceiling round truncate numerator denominator expt
    exact-integer-sqrt number->string string->number exact-integer? square floor/ floor-quotient floor-remainder
    pair? cons car cdr set-car! set-cdr! caar cadr cdar cddr null? list? list make-list length append reverse list-tail list-ref
    memq memv member assq assv assoc symbol? symbol->string string->symbol
    char? char->integer integer->char char=? char<? char>? char<=? char>=?
    string? make-string string string-length string-ref string-set! string=? string<? string>? string<=? string>=?
    substring string-append string->list list->string string-for-each string-copy
    vector? make-vector vector vector-length vector-ref vector-set! vector->list list->vector vector-map vector-for-each vector-append
    bytevector? make-bytevector bytevector bytevector-u8-ref bytevector-u8-set! bytevector-length utf8->string string->utf8
    bytevector-copy bytevector-append
    current-output-port eof-object eof-object? read-char peek-char write-char newline open-input-string
    open-output-string get-output-string read-line write-string)
  (import (except (chezscheme) define-record-type error string-copy bytevector-copy vector-append)
          (prefix (only (chezscheme) define-record-type error string-copy bytevector-copy) chez:))

  ;; For constructors that have all the fields in their order, as they have here; else it does not compile.
  (define-syntax define-record-type
    (lambda (x)
      (define (field f)
        (syntax-case f ()
          ((name get) #'(immutable name get))
          ((name get set) #'(mutable name get set))))
      (syntax-case x ()
        ((_ name (make argument ...) test (f more ...) ...)
         (equal? (syntax->datum #'(argument ...)) (syntax->datum #'(f ...)))
         (with-syntax (((part ...) (map field #'((f more ...) ...))))
           #'(chez:define-record-type (name make test) (fields part ...)))))))

  (define (error message . irritants) (apply chez:error #f message irritants))
  (define (exact-integer? x) (or (fixnum? x) (bignum? x)))
  (define (square x) (* x x))
  (define (floor-quotient a b) (quotient (- a (modulo a b)) b))
  (define (floor-remainder a b) (modulo a b))
  (define (floor/ a b) (let ((r (modulo a b))) (values (quotient (- a r) b) r)))
  (define string-copy
    (case-lambda ((s) (chez:string-copy s)) ((s start) (substring s start (string-length s))) ((s start end) (substring s start end))))
  (define bytevector-copy
    (case-lambda
      ((v) (chez:bytevector-copy v))
      ((v start) (bytevector-copy v start (bytevector-length v)))
      ((v start end) (let ((new (make-bytevector (- end start)))) (bytevector-copy! v start new 0 (- end start)) new))))
  (define (bytevector-append . parts)
    (let ((new (make-bytevector (apply + (map bytevector-length parts)))))
      (let loop ((parts parts) (at 0))
        (if (null? parts)
            new
            (let ((n (bytevector-length (car parts))))
              (bytevector-copy! (car parts) 0 new at n)
              (loop (cdr parts) (+ at n)))))))
  (define (vector-append . parts)
    (let ((new (make-vector (apply + (map vector-length parts)))))
      (let loop ((parts parts) (at 0))
        (if (null? parts)
            new
            (let ((n (vector-length (car parts))))
              (do ((i 0 (+ i 1))) ((= i n)) (vector-set! new (+ at i) (vector-ref (car parts) i)))
              (loop (cdr parts) (+ at n)))))))
  (define read-line (case-lambda ((port) (get-line port)) (() (get-line (current-input-port)))))
  (define write-string (case-lambda ((s port) (put-string port s)) ((s) (put-string (current-output-port) s)))))
