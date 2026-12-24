;; Section 2: lexical conventions
(import (scheme base) (scheme read) (scheme write) (check))

(define (cdddr x) (cdr (cddr x)))
(define (caddr x) (car (cddr x)))

(define (read-string-datum s) (read (open-input-string s)))
(define-syntax check-read
  (syntax-rules () ((_ text expected) (check (read-string-datum text) => expected))))

;; 2.1 Identifiers
(check (map symbol? '(... + +soup+ <=? ->string a34kTMNs lambda list->vector q V17a |two words| |two\x20;words|
                      the-word-recursion-has-many-meanings))
       => '(#t #t #t #t #t #t #t #t #t #t #t #t #t))
(check (eq? '|two words| '|two\x20;words|) => #t)
(check (eq? '|foo| 'foo) => #t)
(check (eq? 'abc 'ABC) => #f)
(check (symbol->string '|a\tb|) => "a\tb")
(check (symbol->string '||) => "")
(check (string->symbol "|") => '|\||)
(check (map symbol? '(- -- -a +a +.a .a ..a !$%&*/:<=>?^_~ é λ)) => '(#t #t #t #t #t #t #t #t #t #t))
(check-read "|H\\x65;llo|" 'Hello)
(check-read "#!fold-case ABC" 'abc)
(check-read "#!fold-case #\\A" #\A)
(check-read "#!fold-case (ABC #!no-fold-case ABC)" '(abc ABC))
(check-read "#!fold-case STRASSE" 'strasse)

;; 2.2 Whitespace and comments
(check '(1 ; to the end of the line
         #| a block #| nested |# comment |# 2 #;3 #;(4 5) #; 6 7)
       => '(1 2 7))
(check-read "#|x|#1" 1)
(check-read "(1 #;2)" '(1))
(check-read "(1 . #;x 2 #;y)" '(1 . 2))
(check-read "#;#;a b c" 'c)

;; 2.3 Other notations
(check-read "'a" ''a)
(check-read "`(a ,b ,@c)" '(quasiquote (a (unquote b) (unquote-splicing c))))
(check (list #t #true #f #false) => (list (= 1 1) (= 1 1) (= 1 2) (= 1 2)))
(check-read "#T" #t)
(check-read "#FALSE" #f)
(check '#(a #(b)) => (vector 'a (vector 'b)))
(check #u8(0 10 255) => (bytevector 0 10 255))
(check-read "#U8(1)" (bytevector 1))
(check-read "(a . (b . (c)))" '(a b c))
(check-read "#d10" 10)
(check-read "#x-FF" -255)
(check-read "#b1010" 10)
(check-read "#o17" 15)
(check-read "#e1.5e1" 15)
(check-read "#i10" 10.)
(check-read "#x#e10" 16)
(check-read "#e#x10" 16)
(check (list #\a #\A #\( #\space #\newline #\x41 #\λ) => (map integer->char '(97 65 40 32 10 65 955)))
(check (map char->integer '(#\alarm #\backspace #\delete #\escape #\null #\return #\tab)) => '(7 8 127 27 0 13 9))

;; 2.4 Datum labels
(define (cdddr x) (cdr (cddr x)))
(define (caddr x) (car (cddr x)))
(let ((x (read-string-datum "#0=(a b . #0#)")))
  (check (list (car x) (cadr x) (eq? x (cddr x))) => '(a b #t)))
(let ((x (read-string-datum "(#1=(x) #1# #1#)")))
  (check x => '((x) (x) (x)))
  (check (eq? (car x) (caddr x)) => #t))
(let ((x (read-string-datum "#0=#(1 #0# #1=\"s\" #1#)")))
  (check (eq? x (vector-ref x 1)) => #t)
  (check (eq? (vector-ref x 2) (vector-ref x 3)) => #t))
(let ((x '#0=(a b c . #0#)))
  (check (eq? x (cdddr x)) => #t))
(let ((x (read-string-datum "#0=(#1=(#0# . #1#) #0#)")))
  (check (and (eq? x (cadr x)) (eq? x (caar x)) (eq? (car x) (cdar x))) => #t))

;; Errors
(define-syntax check-read-error
  (syntax-rules ()
    ((_ text) (check (guard (e ((read-error? e) 'read-error)) (read-string-datum text)) => 'read-error))))
(check-read-error "(1 2")
(check-read-error ")")
(check-read-error "#(1 . 2)")
(check-read-error "\"abc")
(check-read-error "(1 . )")
(check-read-error "#\\notachar")
(check-read-error "#0#")
(check-read-error "|abc")
(check-read-error "#u8(256)")
(check (eof-object? (read-string-datum "  ; nothing\n")) => #t)
(finish)
