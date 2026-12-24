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
(define (%member? table c) (if (%unicode-group table (char->integer c)) #t #f))
(define (%convert-char table c)
  (let* ((n (char->integer c)) (at (%unicode-group table n)))
    (if at (integer->char (+ n (vector-ref table (+ at 3)))) c)))

(define (r7:char-alphabetic? c) (if (%ascii? c) (char-alphabetic? c) (%member? %letters c)))
(define (r7:char-numeric? c) (if (%ascii? c) (char-numeric? c) (%member? %decimal-digits c)))
(define (r7:char-upper-case? c) (if (%ascii? c) (char-upper-case? c) (%member? %upper-case c)))
(define (r7:char-lower-case? c) (if (%ascii? c) (char-lower-case? c) (%member? %lower-case c)))
(define (r7:char-whitespace? c)
  (if (%ascii? c)
      (char-whitespace? c)
      (let ((n (char->integer c)))
        (if (or (memv n '(#x85 #xA0 #x1680 #x2028 #x2029 #x202F #x205F #x3000)) (<= #x2000 n #x200A)) #t #f))))

(define (r7:char-upcase c) (if (%ascii? c) (char-upcase c) (%convert-char %to-upper c)))
(define (r7:char-downcase c) (if (%ascii? c) (char-downcase c) (%convert-char %to-lower c)))
(define (r7:char-foldcase c)
  (cond ((%ascii? c) (char-downcase c))
        ((%unicode-group %to-folded (char->integer c)) (%convert-char %to-folded c))
        (else (%convert-char %to-lower c))))

;; The value of a decimal digit, or #f. Groups of digits go from 0 to 9.
(define (r7:digit-value c)
  (let* ((n (char->integer c)) (at (%unicode-group %decimal-digits n)))
    (if at (- n (vector-ref %decimal-digits at)) #f)))

;; (char<? a b c ...), and the same after folding the arguments.
(define-macro (%define-char-comparison op)
  (let ((name (symbol-append "r7:char" op "?")) (ci (symbol-append "r7:char-ci" op "?")))
    `(begin
       (define (,name a . l)
         (%chain (lambda (a b) (,op (char->integer a) (char->integer b))) a l))
       (define (,ci a . l)
         (%chain (lambda (a b) (,op (char->integer (r7:char-foldcase a)) (char->integer (r7:char-foldcase b))))
                 a l)))))
(%define-char-comparison =)
(%define-char-comparison <)
(%define-char-comparison >)
(%define-char-comparison <=)
(%define-char-comparison >=)
