; Things that the Gambit shim does not do like us, for good reasons.
(include "../show.scm")
(define (list . l) l)
; source text is UTF-8
(show #\λ #\é #\€ #\𝄞 (string-length "λ") 'λx (string-length (symbol-name 'λ)))
; letrec is letrec*
(show (letrec ((a 1) (b (+ a 1))) b))
; a definition replaces a macro, and conversely
(define-macro (h x) (list 'quote x))
(show (h (1 2)))
(define (h x) (list 'procedure x))
(show (h (+ 1 2)))
(define-macro (h x) ''macro)
(show (h 1))
; redefined primitives
(define (car2 x) (car x))
(define old-car car)
(define (caar x) (car (car x)))
(define car (lambda (x) 'mine))
(show (car '(1)) (car2 '(1)))
(define car old-car)
(show (car '(1)))
; square brackets
(show '[a (b) [c]] '#([1]) [car '(1)])
; an empty begin
(show (begin))
; a definition in a body shadows a macro, at once
(define-macro (twice x) (cons 'begin (cons x (cons x '()))))
(define (body-shadow) (define (twice x) (* x 2)) (twice 21))
(show (body-shadow))
; reading a variable before its definition is an error that names it
(define (%trap op a b) (list op a b))
(show (letrec ((a b) (b 1)) a) (letrec ((a (lambda () b)) (c (a)) (b 1)) c))
(define (early) (define x y) (define y 1) x)
(show (early))
; argument checks that the shim does not have
(show (apply + 5) (apply + '(1 . 2)) (apply car '(1 2)) (call/cc (lambda (k) (k 1 2))) (call/cc 5) (-) (%record))
(show (byte-ref "abc" 3) (byte-ref "abc" -1) (byte-set! "abc" 0 256) (byte-ref 'abc 0) (string-length 5) (vector-length "a"))
(show (make-vector -1 0) (make-vector 'a 0) (make-string -1 0) (make-string 1 256) (make-string 1 'a))
(show (string=? "a" 'a) (string-hash 'a) (string->symbol 'a) (make-symbol 5) (symbol-name "a") (symbol-hash 5) (symbol-value "a") (set-symbol-value! 5 5) (symbol-bound? 5))
(show (char->integer 5) (integer->char -1) (integer->char 1114112) (integer->char #\a) (fixnum->flonum 1.) (flonum->fixnum 1) (flonum->fixnum 1e30) (flonum->fixnum +nan.0))
(show (flsqrt 4) (flfloor 1) (flonum-high 1) (flonum-low 'a) (make-flonum -1 0) (make-flonum 0 4294967296) (set-car! 1 2) (set-cdr! '() 3))
(show (%read 'a "" 0 0) (%write 1 "abc" 2 2) (%open 5 0) (%open "x" 3) (%close "a") (%exit 'a))
(show (string-copy! (make-string 2 0) 1 "abc" 0 2) (string-copy! "abc" 0 "abc" 2 2) (string-copy! "abc" -1 "abc" 0 0) (string-copy! "a" 0 "abc" 0 -1))
(show (%find-byte 'a 97 0 1) (%find-byte "abc" #\a 0 3) (%find-byte "abc" 97 -1 3) (%find-byte "abc" 97 0 4) (%find-byte "abc" 97 0 #f))
(show (apply + '(1 2 x 4)) (apply < '(1 x 3)) (apply < '(3 2 x)) (+ 1 'x 3))
