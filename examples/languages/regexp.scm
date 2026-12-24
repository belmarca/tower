;; Regular expressions, as a language: a matcher that interprets their syntax tree.
;;
;;     (regexp-search "[0-9]+-[0-9]+" text)    the position after the first match, or #f
;;
;; A pattern known at compile time becomes a procedure that does nothing but compare
;; characters: see `define-regexp' at the end, and docs/SPECIALIZE.md.

;; ---- Syntax: text -> tree -------------------------------------------------------------------
;;
;;   (char c)  (any)  (set (from . to) ...)  (not-set (from . to) ...)     one character
;;   (seq a b)  (or a b)  (star a)  (empty)  (start)  (end)

(define (parse-regexp s)
  (define at 0)
  (define (peek) (if (< at (string-length s)) (string-ref s at) #f))
  (define (next!) (let ((c (peek))) (set! at (+ at 1)) c))
  (define (alternatives)
    (let ((a (sequence)))
      (if (eqv? (peek) #\|) (begin (next!) (list 'or a (alternatives))) a)))
  (define (sequence)
    (if (memv (peek) '(#f #\| #\))) '(empty)
        (let ((a (repeated (single))))
          (if (memv (peek) '(#f #\| #\))) a (list 'seq a (sequence))))))
  (define (repeated a)
    (case (peek)
      ((#\*) (next!) (repeated (list 'star a)))
      ((#\+) (next!) (repeated (list 'seq a (list 'star a))))
      ((#\?) (next!) (repeated (list 'or a '(empty))))
      (else a)))
  (define (single)
    (let ((c (next!)))
      (case c
        ((#\.) '(any))
        ((#\^) '(start))
        ((#\$) '(end))
        ((#\() (let ((a (alternatives))) (next!) a))
        ((#\[) (if (eqv? (peek) #\^) (begin (next!) (cons 'not-set (ranges))) (cons 'set (ranges))))
        ((#\\) (escape (next!)))
        (else (list 'char c)))))
  (define (escape c)
    (case c
      ((#\d) '(set (#\0 . #\9)))
      ((#\w) '(set (#\a . #\z) (#\A . #\Z) (#\0 . #\9) (#\_ . #\_)))
      ((#\s) '(set (#\space . #\space) (#\tab . #\return)))
      (else (list 'char c))))
  (define (ranges)
    (let ((c (next!)))
      (cond ((or (not c) (eqv? c #\])) '())
            ((and (eqv? (peek) #\-) (< (+ at 1) (string-length s)) (not (eqv? (string-ref s (+ at 1)) #\])))
             (next!) (let ((to (next!))) (cons (cons c to) (ranges))))
            (else (cons (cons c c) (ranges))))))
  (let ((r (alternatives)))
    (if (peek) (error "regexp: unexpected" (peek) s) r)))

;; ---- Matching ----------------------------------------------------------------------------------

;; Does r match s from position i on, in such a way that (k j) is true for the position j
;; after the match? The result is that of k.
(define (match-regexp r s i k)
  (match r
    (('empty) (k i))
    (('start) (and (= i 0) (k i)))
    (('end) (and (= i (string-length s)) (k i)))
    (('seq a b) (match-regexp a s i (lambda (i) (match-regexp b s i k))))
    (('or a b) (or (match-regexp a s i k) (match-regexp b s i k)))
    (('star a)
     (or (match-regexp a s i (lambda (j) (and (> j i) (match-regexp r s j k))))
         (k i)))
    (_ (and (< i (string-length s)) (matches-char? r (byte-ref s i)) (k (+ i 1))))))

(define (matches-char? r c)
  (match r
    (('char d) (= c (char->integer d)))
    (('any) (not (= c 10)))
    (('set . ranges) (in-ranges? c ranges))
    (('not-set . ranges) (not (in-ranges? c ranges)))))

(define (in-ranges? c ranges)
  (if (null? ranges) #f
      (let ((from (char->integer (caar ranges))) (to (char->integer (cdar ranges))))
        (or (if (= from to) (= c from) (and (>= c from) (<= c to)))
            (in-ranges? c (cdr ranges))))))

;; The end of the first match in s, starting at i or later.
(define (search-regexp r s i)
  (cond ((match-regexp r s i (lambda (j) j)))
        ((< i (string-length s)) (search-regexp r s (+ i 1)))
        (else #f)))

;; ---- For users -----------------------------------------------------------------------------------

(define (regexp-search pattern s) (search-regexp (parse-regexp pattern) s 0))

;; (define-regexp name "pattern"): (name s i) is the end of the first match from i on. The
;; pattern is parsed by the macro, and what is left of the interpreter is a matcher for it.
(define-macro (define-regexp name pattern)
  `(define (,name s i) (specialized (search-regexp ',(parse-regexp pattern) s i))))
