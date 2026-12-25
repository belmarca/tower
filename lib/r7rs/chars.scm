;;; chars.scm -- characters, with the whole of Unicode.
;;;
;;; ASCII, nearly all of what programs see, is handled by the core's procedures.
;;; The rest is looked up in the tables of unicode.scm.

;; Where the group [start end step value] of character number n is in a table, or
;; #f. Binary search for the last group that starts at or before n.
(define (%unicode-group table n)
  (let loop ((low 0) (high (quotient (vector-length table) 4)))
    (if (= low high)
        (let ((at (* 4 (- low 1))))
          (and (>= at 0)
               (<= n (vector-ref table (+ at 1)))
               (eq? 0 (remainder (- n (vector-ref table at)) (vector-ref table (+ at 2))))
               at))
        (let ((middle (quotient (+ low high) 2)))
          (if (<= (vector-ref table (* 4 middle)) n)
              (loop (+ middle 1) high)
              (loop low middle))))))

(define (%ascii? c) (< (char->integer c) 128))
;; These get the character and its number.
(define (%member? table n) (if (%unicode-group table n) #t #f))
(define (%convert-char table c n)
  (let ((at (%unicode-group table n))) (if at (integer->char (+ n (vector-ref table (+ at 3)))) c)))

;; (define (r7:name c) ascii other), where n is the number of the character c.
(define-macro (%define-char-procedure name ascii other)
  `(define (,(symbol-append "r7:" name) c) (let ((n (%code c ',name))) (if (< n 128) ,ascii ,other))))
(%define-char-procedure char-alphabetic? (char-alphabetic? c) (%member? %letters n))
(%define-char-procedure char-numeric? (char-numeric? c) (%member? %decimal-digits n))
(%define-char-procedure char-upper-case? (char-upper-case? c) (%member? %upper-case n))
(%define-char-procedure char-lower-case? (char-lower-case? c) (%member? %lower-case n))
(%define-char-procedure char-whitespace? (char-whitespace? c)
  (if (or (memv n '(#x85 #xA0 #x1680 #x2028 #x2029 #x202F #x205F #x3000)) (<= #x2000 n #x200A)) #t #f))

(%define-char-procedure char-upcase (char-upcase c) (%convert-char %to-upper c n))
(%define-char-procedure char-downcase (char-downcase c) (%convert-char %to-lower c n))
(%define-char-procedure char-foldcase (char-downcase c)
  (%convert-char (if (%unicode-group %to-folded n) %to-folded %to-lower) c n))

;; The value of a decimal digit, or #f. Groups of digits go from 0 to 9.
(define (r7:digit-value c)
  (let* ((n (%code c 'digit-value)) (at (%unicode-group %decimal-digits n)))
    (if at (- n (vector-ref %decimal-digits at)) #f)))

;; (char<? a b c ...), and the same after folding the arguments.
(define-macro (%define-char-comparison op)
  (let ((name (symbol-append "r7:char" op "?")) (ci (symbol-append "r7:char-ci" op "?")))
    `(begin
       (define (,name a . l)
         (%chain (lambda (a b) (,op (%code a ',(symbol-append "char" op "?")) (%code b ',(symbol-append "char" op "?")))) a l))
       (define (,ci a . l)
         (define (folded c)
           (if (char? c) (char->integer (r7:char-foldcase c)) (%wrong ',(symbol-append "char-ci" op "?") "not a character" c)))
         (%chain (lambda (a b) (,op (folded a) (folded b))) a l)))))
(%define-char-comparison =)
(%define-char-comparison <)
(%define-char-comparison >)
(%define-char-comparison <=)
(%define-char-comparison >=)

;; For two arguments: see r7rs-binary-versions in src/r7rs-names.scm.
(define (%char=? a b) (= (%code a 'char=?) (%code b 'char=?)))
(define (%char<? a b) (< (%code a 'char<?) (%code b 'char<?)))
