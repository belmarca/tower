(include "../show.scm")
; literals and the reader
(show 0 -0 +7 -12 1152921504606846975 -1152921504606846976)
(show #x10 #xff #xFF #x-1f)
(show 1.5 -.5 1e10 1. .5e-3 1E2 +inf.0 -inf.0 +nan.0 -0.0 0.0 1e300 1e-300 5e-324)
(show #\a #\space #\newline #\tab #\return #\nul #\x41 #\x #\x3bb #\( #\) #\; #\" #\')
(show "" "abc" "a\"b\\c" "tab\there" "\x41;\x62;")
(show (string-length "\0\n") (byte-ref "\xff;" 0) (byte-ref "\0" 0))
(show 'foo 'Foo '+ '- '... '1+ '-x '+5x '.x '<=? 'a.b '- '->x 'e1 '1e 'a#b)
(show '(1 2 3) '(1 . 2) '(1 2 . 3) '(1 . (2 . (3 . ()))) '() '(()))
(show '#(1 2 3) '#() #(a #(b) "c") '(#t #f))
(show ''a '`(a ,b ,@c) '(quote . a))
(show '(a ; comment
        b #;(hidden (1 2)) c #| block #| nested |# still |# d #;#;x y e #;'z))
(show '(a . #;b c) '(a #;b . c) '(a . c #;b))
(show 'a'b)
(show '("a""b"c"d"))
; eq?
(show (eq? 'a 'a) (eq? "a" "a") (eq? '() '()) (eq? 5 5) (eq? #\a #\a) (eq? 'a 'A))
; pairs
(define p (cons 1 2))
(show (car p) (cdr p) (set-car! p 3) (set-cdr! p '(4)) p)
; predicates
(define things (cons 1 (cons 1.5 (cons 1e300 (cons #\a (cons 'a (cons "a" (cons (vector) (cons car
  (cons (lambda () 1) (cons (%record 'r) (cons '() (cons '(1) (cons #t (cons #f (cons (void) (cons (eof-object) '())))))))))))))))))
(define (map1 f l) (if (null? l) '() (let ((x (f (car l)))) (cons x (map1 f (cdr l))))))
(define (row name f) (show name (map1 (lambda (x) (if (f x) 1 0)) things)))
(row 'pair? pair?) (row 'null? null?) (row 'fixnum? fixnum?) (row 'flonum? flonum?)
(row 'char? char?) (row 'symbol? symbol?) (row 'string? string?) (row 'vector? vector?)
(row 'procedure? procedure?) (row 'record? record?)
(show (call/cc procedure?))
; vectors
(define v (vector 1 "two" 'three))
(show v (vector-length v) (vector-ref v 0) (vector-ref v 2) (vector-set! v 0 'x) v)
(show (make-vector 3 'a) (make-vector 0 0) (vector) (vector-length (vector)))
; strings
(define s (make-string 5 97))
(show s (string-length s) (byte-set! s 1 98) (byte-ref s 1) s (make-string 0 0))
(show (string-copy! s 0 "xyz" 1 2) s)
(define o (make-string 6 0))
(string-copy! o 0 "abcdef" 0 6)
(string-copy! o 2 o 0 4) (show o)
(string-copy! o 0 "abcdef" 0 6)
(string-copy! o 0 o 2 4) (show o)
(string-copy! o 6 "" 0 0) (show o)
(show (%find-byte "abcab" 98 0 5) (%find-byte "abcab" 98 2 5) (%find-byte "abcab" 98 2 4) (%find-byte "abcab" 98 5 5) (%find-byte "abcab" 98 7 5) (%find-byte "" 0 0 0) (%find-byte "abc" 353 0 3) (%find-byte "abc" 97 0 -1))
(show (string=? "abc" "abc") (string=? "abc" "abd") (string=? "" "") (string=? "a" "ab"))
(show (string-hash "") (string-hash "a") (string-hash "hello world, this is a long string"))
; symbols
(show (string->symbol "abc") (eq? (string->symbol "abc") 'abc) (eq? (make-symbol "abc") 'abc))
(show (symbol? (make-symbol "x")) (symbol-name 'abc) (symbol-name (make-symbol "u")))
(show (= (symbol-hash 'abc) (string-hash "abc")) (= (symbol-hash (make-symbol "abc")) (string-hash "abc")))
(define name (make-string 2 97)) (define sym (string->symbol name)) (byte-set! name 0 98)
(show sym (eq? sym 'aa))
(show (symbol-bound? 'car) (symbol-bound? 'nonesuch) (symbol-value 's) (set-symbol-value! 'nonesuch 5) nonesuch)
; characters
(show (char->integer #\A) (integer->char 955) (integer->char 0) (integer->char 1114111))
; records
(define t (vector 'type))
(define r (%record t 1 2))
(show (%record? r t) (%record? r 'x) (%record? 5 t) (%record-ref r 1) (%record-ref r 2) (%record-set! r 1 'one) (%record-ref r 1))
(show (record? r) (vector? r) (eq? (%record-ref r 0) t))
; void
(show (void) (if #f #f) (eof-object) (eq? (void) (if #f #f)))
