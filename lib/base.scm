;;; base.scm -- lists, vectors, numbers, characters, strings, symbols, sorting.
;;;
;;; Conventions. Procedures stop at the end of a list with `pair?', so an
;;; improper tail is mostly ignored rather than reported. Wrong argument types
;;; are normally caught by the primitives underneath. Optional arguments are
;;; shown in [brackets]. `not', `eqv?' and `equal?' are in macros.scm.

;;; ---------------------------------------------------------------- Constants

(define (boolean? x) (if (eq? x #t) #t (eq? x #f)))
(define (void? x) (eq? x (void)))
(define (eof-object? x) (eq? x (eof-object)))

;; x, which the caller promises to call only until it returns itself: see src/downward.scm.
(define (%downward x) x)

;;; ---------------------------------------------------------------- Pairs

(define (caar x) (car (car x)))
(define (cadr x) (car (cdr x)))
(define (cdar x) (cdr (car x)))
(define (cddr x) (cdr (cdr x)))
(define (caaar x) (car (caar x)))
(define (caadr x) (car (cadr x)))
(define (cadar x) (car (cdar x)))
(define (caddr x) (car (cddr x)))
(define (cdaar x) (cdr (caar x)))
(define (cdadr x) (cdr (cadr x)))
(define (cddar x) (cdr (cdar x)))
(define (cdddr x) (cdr (cddr x)))
(define (cadddr x) (car (cdddr x)))
(define (cddddr x) (cdr (cdddr x)))

;;; ---------------------------------------------------------------- Lists

(define (list . l) l)

;; Is x a proper list? The hare moves two pairs at a time, the tortoise one: if
;; they meet the list is circular.
(define (list? x)
  (let loop ((hare x) (tortoise x))
    (if (pair? hare)
        (let ((hare (cdr hare)))
          (if (pair? hare)
              (let ((hare (cdr hare)) (tortoise (cdr tortoise)))
                (if (eq? hare tortoise) #f (loop hare tortoise)))
              (null? hare)))
        (null? hare))))

(define (length l)
  (let loop ((p l) (n 0))
    (cond ((pair? p) (loop (cdr p) (+ n 1)))
          ((null? p) n)
          (else (%trap 'length l #f)))))

;; (specialize f a ...): a procedure p, such that (p b ...) is (f a ... b ...). The compiler makes
;; code for it, that of f with these arguments: see docs/SPECIALIZE.md. Without it, this will do.
(define (specialize f . known) (lambda more (apply f (append known more))))
(define append
  (case-lambda
    ((a b) (%append2 a b))
    (lists
     (let loop ((l lists))
       (cond ((null? l) '())
             ((null? (cdr l)) (car l))
             (else (%append2 (car l) (loop (cdr l)))))))))

(define (append-reverse l tail)
  (if (pair? l) (append-reverse (cdr l) (cons (car l) tail)) (if (null? l) tail (%trap 'reverse l #f))))

(define (reverse l) (append-reverse l '()))

(define (list-tail l k)
  (if (eq? k 0) l (list-tail (cdr l) (- k 1))))

(define (list-ref l k) (car (list-tail l k)))

;; The first k elements.
(define (list-head l k)
  (if (eq? k 0) '() (cons (car l) (list-head (cdr l) (- k 1)))))

(define (last-pair l)
  (if (pair? (cdr l)) (last-pair (cdr l)) l))

(define (last l) (car (last-pair l)))

(define (list-copy l) (if (pair? l) (cons (car l) (list-copy (cdr l))) l))

;; start, start+1 ... (n numbers)
(define (iota n . start)
  (let ((start (if (pair? start) (car start) 0)))
    (let loop ((i (- n 1)) (l '()))
      (if (< i 0) l (loop (- i 1) (cons (+ start i) l))))))

(define (memq x l)
  (if (pair? l) (if (eq? x (car l)) l (memq x (cdr l))) #f))
(define (memv x l)
  (if (pair? l) (if (eqv? x (car l)) l (memv x (cdr l))) #f))
(define (member x l)
  (if (pair? l) (if (equal? x (car l)) l (member x (cdr l))) #f))

(define (assq x l)
  (if (pair? l) (if (eq? x (caar l)) (car l) (assq x (cdr l))) #f))
(define (assv x l)
  (if (pair? l) (if (eqv? x (caar l)) (car l) (assv x (cdr l))) #f))
(define (assoc x l)
  (if (pair? l) (if (equal? x (caar l)) (car l) (assoc x (cdr l))) #f))

;;; ---------------------------------------------------------------- Multiple values

;; Several values, or none, travel as one: a record that call-with-values opens.
(define-record multiple values)
(define (%list->values l) (if (and (pair? l) (null? (cdr l))) (car l) (make-multiple l)))
(define (%values->list x) (if (multiple? x) (multiple-values x) (list x)))

(define (values . l) (%list->values l))
(define (call-with-values producer consumer)
  (let ((x (producer)))
    (if (multiple? x) (apply consumer (multiple-values x)) (consumer x))))

;;; ---------------------------------------------------------------- Higher order

;; Elements are processed first to last. With several lists, stop with the
;; shortest.
(define map
  (case-lambda
    ((f l) (%map1 f l))
    ((f l m)
     (let loop ((l l) (m m))
       (if (and (pair? l) (pair? m))
           (let ((x (f (car l) (car m)))) (cons x (loop (cdr l) (cdr m))))
           (begin (%check-ends 'map (list l m)) '()))))
    ((f l . more)
     (let loop ((ls (cons l more)))
       (if (%all-pairs? ls)
           (let ((x (apply f (%cars ls))))
             (cons x (loop (%cdrs ls))))
           (begin (%check-ends 'map ls) '()))))))

(define for-each
  (case-lambda
    ((f l)
     (let loop ((l l))
       (cond ((pair? l) (f (car l)) (loop (cdr l)))
             ((not (null? l)) (%trap 'for-each l #f)))))
    ((f l m)
     (let loop ((l l) (m m))
       (if (and (pair? l) (pair? m))
           (begin (f (car l) (car m)) (loop (cdr l) (cdr m)))
           (%check-ends 'for-each (list l m)))))
    ((f l . more)
     (let loop ((ls (cons l more)))
       (if (%all-pairs? ls)
           (begin (apply f (%cars ls)) (loop (%cdrs ls)))
           (%check-ends 'for-each ls))))))

(define (%all-pairs? ls)
  (or (null? ls) (and (pair? (car ls)) (%all-pairs? (cdr ls)))))
;; Those that are longer than the shortest one are not looked at any further.
(define (%check-ends who ls)
  (when (pair? ls)
    (if (not (or (pair? (car ls)) (null? (car ls)))) (%trap who (car ls) #f))
    (%check-ends who (cdr ls))))
;; (%map1 car ls) and (%map1 cdr ls), but smaller.
(define (%cars ls) (if (null? ls) '() (cons (car (car ls)) (%cars (cdr ls)))))
(define (%cdrs ls) (if (null? ls) '() (cons (cdr (car ls)) (%cdrs (cdr ls)))))

;; For src/forwards.scm: a list from head to end, whose last cdr is still open, if nobody has captured the stack since the pair `end' was
;; made. Else nobody may change it, and p begins another one. What remembers both takes the place of the head.
(define-record %pieces head end first)
(define (%detached head end p) (make-%pieces head end p))
;; All pieces, and then `rest', as one list. What others can see is copied, the last piece usually not.
(define (%joined head end rest)
  (if (and (%open? end) (not (pair? head)))
      (begin (%set-cdr! end rest) (%joined (%pieces-head head) (%pieces-end head) (%pieces-first head)))
      (let loop ((head head) (end end) (rest rest))
        (if (pair? head) (%copied-until head end rest)
            (loop (%pieces-head head) (%pieces-end head) (%copied-until (%pieces-first head) end rest))))))
(define (%copied-until l end rest)
  (if (eq? l end) (cons (car l) rest) (cons (car l) (%copied-until (cdr l) end rest))))

(define (append-map f l)
  (let loop ((x '()) (l l))              ; x: what is left of the last result
    (cond ((pair? x) (cons (car x) (loop (cdr x) l)))
          ((not (null? x)) (%trap 'append x #f))
          ((pair? l) (loop (f (car l)) (cdr l)))
          ((null? l) '())
          (else (%trap 'append-map l #f)))))

(define (filter keep? l)
  (cond ((not (pair? l)) (if (null? l) '() (%trap 'filter l #f)))
        ((keep? (car l)) (cons (car l) (filter keep? (cdr l))))
        (else (filter keep? (cdr l)))))

(define (remove drop? l) (filter (lambda (x) (not (drop? x))) l))

(define (delete x l) (filter (lambda (y) (not (equal? x y))) l))

;; Keep the first occurrence of each element.
(define (delete-duplicates l)
  (let loop ((l l) (seen '()))
    (cond ((not (pair? l)) (reverse seen))
          ((member (car l) seen) (loop (cdr l) seen))
          (else (loop (cdr l) (cons (car l) seen))))))

(define (fold-left f acc l)             ; (f (f (f acc 1) 2) 3)
  (if (pair? l) (fold-left f (f acc (car l)) (cdr l)) (if (null? l) acc (%trap 'fold-left l #f))))

(define (fold-right f acc l)            ; (f 1 (f 2 (f 3 acc)))
  (if (pair? l) (f (car l) (fold-right f acc (cdr l))) (if (null? l) acc (%trap 'fold-right l #f))))

;; The first element satisfying ok?, or #f.
(define (find ok? l)
  (cond ((not (pair? l)) #f) ((ok? (car l)) (car l)) (else (find ok? (cdr l)))))

(define (list-index ok? l)
  (let loop ((l l) (i 0))
    (cond ((not (pair? l)) #f) ((ok? (car l)) i) (else (loop (cdr l) (+ i 1))))))

;; The first true value of (f x), or #f.
(define (any f l)
  (and (pair? l) (or (f (car l)) (any f (cdr l)))))

(define (every f l)
  (cond ((not (pair? l)) #t) ((null? (cdr l)) (f (car l))) (else (and (f (car l)) (every f (cdr l))))))

;;; ---------------------------------------------------------------- Vectors

(define (list->vector l) (if (list? l) (%list->vector l) (%trap 'list->vector l #f)))
(define (vector->list v) (%vector->list v))

(define (vector-fill! v x)
  (do ((i (- (vector-length v) 1) (- i 1))) ((< i 0)) (vector-set! v i x)))

;; Same arguments as string-copy!; source and destination may overlap.
(define (vector-copy! dst at src start count)
  (if (< start at)
      (do ((i (- count 1) (- i 1))) ((< i 0))
        (vector-set! dst (+ at i) (vector-ref src (+ start i))))
      (do ((i 0 (+ i 1))) ((>= i count))
        (vector-set! dst (+ at i) (vector-ref src (+ start i))))))

(define (subvector v start end)
  (let ((r (make-vector (- end start) 0)))
    (vector-copy! r 0 v start (- end start))
    r))

(define (vector-copy v) (subvector v 0 (vector-length v)))

;; A copy of length n >= (vector-length v), padded with #f.
(define (vector-grow v n)
  (let ((r (make-vector n #f)))
    (vector-copy! r 0 v 0 (vector-length v))
    r))

(define (vector-append a b)
  (let ((r (vector-grow a (+ (vector-length a) (vector-length b)))))
    (vector-copy! r (vector-length a) b 0 (vector-length b))
    r))

(define (vector-map f v)
  (let ((n (vector-length v)))
    (let ((r (make-vector n 0)))
      (do ((i 0 (+ i 1))) ((= i n) r) (vector-set! r i (f (vector-ref v i)))))))

(define (vector-for-each f v)
  (let ((n (vector-length v)))
    (do ((i 0 (+ i 1))) ((= i n)) (f (vector-ref v i)))))

;;; ---------------------------------------------------------------- Numbers

(define (number? x) (if (fixnum? x) #t (flonum? x)))
(define (integer? x) (or (fixnum? x) (and (flonum? x) (= x (flfloor x)) (= (- x x) 0))))

(define (zero? x) (= x 0))
(define (positive? x) (> x 0))
(define (negative? x) (< x 0))
(define (even? n) (eq? (bitwise-and n 1) 0))
(define (odd? n) (eq? (bitwise-and n 1) 1))

(define (abs x) (if (< x 0) (- x) x))
(define min
  (case-lambda ((a b) (if (< b a) b a)) ((x . l) (fold-left (lambda (a b) (if (< b a) b a)) x l))))
(define max
  (case-lambda ((a b) (if (> b a) b a)) ((x . l) (fold-left (lambda (a b) (if (> b a) b a)) x l))))

;; Like remainder, but the result has the sign of b.
(define (modulo a b)
  (let ((r (remainder a b)))
    (if (or (eq? r 0) (eq? (< r 0) (< b 0))) r (+ r b))))

(define (gcd a b) (if (eq? b 0) (abs a) (gcd b (remainder a b))))

;; Rounding: identity on fixnums; a flonum gives a flonum.
(define (floor x) (if (fixnum? x) x (flfloor x)))
(define (ceiling x) (if (fixnum? x) x (- (flfloor (- x)))))
(define (truncate x) (if (< x 0) (ceiling x) (floor x)))
(define (round x)                       ; to nearest, ties to even
  (if (fixnum? x)
      x
      (let ((low (flfloor x)))
        (let ((d (- x low)))            ; exact
          (cond ((< d 0.5) low)
                ((> d 0.5) (ceiling x))
                ((= d 0.5) (* 2. (flfloor (* 0.5 (+ low 1.)))))
                (else x))))))           ; infinities and nan

(define (exact->inexact x) (if (flonum? x) x (fixnum->flonum x)))
(define (inexact->exact x)
  (if (fixnum? x)
      x
      (let ((n (flonum->fixnum x)))
        (if (= n x) n (%trap 'inexact->exact x #f)))))

;;; ---------------------------------------------------------------- Characters

;; Classification and case mapping know ASCII only.
(define (char=? a b) (= (char->integer a) (char->integer b)))
(define (char<? a b) (< (char->integer a) (char->integer b)))

(define (%char-in? c low high)
  (let ((n (char->integer c))) (and (<= low n) (<= n high))))

(define (char-numeric? c) (%char-in? c 48 57))
(define (char-upper-case? c) (%char-in? c 65 90))
(define (char-lower-case? c) (%char-in? c 97 122))
(define (char-alphabetic? c) (or (char-lower-case? c) (char-upper-case? c)))
(define (char-whitespace? c) (or (eq? c #\space) (%char-in? c 9 13)))
(define (char-upcase c) (if (char-lower-case? c) (integer->char (- (char->integer c) 32)) c))
(define (char-downcase c) (if (char-upper-case? c) (integer->char (+ (char->integer c) 32)) c))

;;; ---------------------------------------------------------------- UTF-8

;; Characters are code points and strings are bytes. string-ref and string-set!
;; deal in single bytes, seen as characters 0 to 255; what converts between
;; strings and sequences of characters (string->list, list->string, read-char,
;; write-char) decodes and encodes UTF-8. All this is the same thing on ASCII.

(define (%utf8-width c)
  (let ((n (char->integer c)))
    (cond ((< n #x80) 1) ((< n #x800) 2) ((< n #x10000) 3) (else 4))))

;; Store c in s at i. Return the index after it.
(define (%utf8-put! s i c)
  (let ((n (char->integer c)) (width (%utf8-width c)))
    (if (= width 1)
        (byte-set! s i n)
        (let loop ((k (- width 1)) (n n))
          (if (= k 0)
              ;; Lead byte: as many high ones as there are bytes.
              (byte-set! s i (+ n (- 256 (shift-right 256 width))))
              (begin
                (byte-set! s (+ i k) (+ #x80 (bitwise-and n #x3F)))
                (loop (- k 1) (shift-right n 6))))))
    (+ i width)))

;; Number of bytes of the character of s at i. A byte that does not start a
;; well-formed sequence counts for one character, of the same number.
(define (%utf8-size s i)
  (define (sequence size low high)      ; the second byte must be in low..high
    (let loop ((j 1) (low low) (high high))
      (cond ((= j size) size)
            ((>= (+ i j) (string-length s)) 1)
            ((and (<= low (byte-ref s (+ i j))) (<= (byte-ref s (+ i j)) high))
             (loop (+ j 1) #x80 #xBF))
            (else 1))))
  (let ((b (byte-ref s i)))
    (cond ((< b #xC2) 1)
          ((< b #xE0) (sequence 2 #x80 #xBF))
          ((< b #xF0) (sequence 3 (if (= b #xE0) #xA0 #x80) (if (= b #xED) #x9F #xBF)))
          ((< b #xF5) (sequence 4 (if (= b #xF0) #x90 #x80) (if (= b #xF4) #x8F #xBF)))
          (else 1))))

(define (%utf8-ref s i size)
  (let ((b (byte-ref s i)))
    (if (= size 1)
        (integer->char b)
        (let loop ((j 1) (n (bitwise-and b (- (shift-right 128 size) 1))))
          (if (= j size)
              (integer->char n)
              (loop (+ j 1) (+ (* n 64) (bitwise-and (byte-ref s (+ i j)) #x3F))))))))

;;; ---------------------------------------------------------------- Strings

(define (string-ref s i) (integer->char (byte-ref s i)))
(define (string-set! s i c) (byte-set! s i (char->integer c)))

(define (string . chars) (list->string chars))

(define (list->string chars)
  (let ((s (make-string (fold-left (lambda (n c) (+ n (%utf8-width c))) 0 chars) 0)))
    (fold-left (lambda (i c) (%utf8-put! s i c)) 0 chars)
    s))

;; As (string-length s), but the error names the procedure that the program has called. The test takes the
;; place of the one that string-length has.
(define-macro (%length-of s who) `(if (string? ,s) (string-length ,s) (%trap ,who ,s #f)))

(define (string->list s)
  (let ((n (%length-of s 'string->list)))
    (let loop ((i 0))
      (if (< i n)
          (let ((size (%utf8-size s i)))
            (cons (%utf8-ref s i size) (loop (+ i size))))
          '()))))

(define (string-copy s) (substring s 0 (%length-of s 'string-copy)))

(define string-append
  (case-lambda ((a b) (%string-append a b))
               (strings (string-append* strings))))

(define (string-append* strings)
  (let ((r (make-string (fold-left (lambda (n s) (+ n (%length-of s 'string-append))) 0 strings) 0)))
    (let loop ((l strings) (at 0))
      (if (pair? l)
          (let ((n (string-length (car l))))
            (string-copy! r at (car l) 0 n)
            (loop (cdr l) (+ at n)))
          r))))

(define (string-join strings separator)
  (if (null? strings)
      ""
      (string-append*
       (cons (car strings)
             (append-map (lambda (s) (list separator s)) (cdr strings))))))

;; Split at each occurrence of an (ASCII) character or a string: "a,,b" -> ("a" "" "b").
(define (string-split s separator)
  (check-arg string? s 'string-split)
  (if (char? separator)
      (%split s 1 (lambda (start) (string-index s separator start)))
      (%split s (string-length (%check-part separator 'string-split)) (lambda (start) (string-search s separator start)))))
(define (%split s n next)               ; (next start): where the next separator is, n bytes long
  (let loop ((start 0))
    (let ((i (next start)))
      (if i
          (cons (substring s start i) (loop (+ i n)))
          (list (substring s start (string-length s)))))))
(define (%check-part s who) (check-arg (lambda (s) (and (string? s) (> (string-length s) 0))) s who))

;; With all occurrences of the string `old' replaced.
(define (string-replace s old new)
  (check-arg string? s 'string-replace)
  (check-arg string? new 'string-replace)
  (string-join (%split s (string-length (%check-part old 'string-replace)) (lambda (start) (string-search s old start))) new))

;; Only the letters of ASCII change: all bytes of the others are above 127.
(define (string-upcase s) (%map-string char-upcase (check-arg string? s 'string-upcase)))
(define (string-downcase s) (%map-string char-downcase (check-arg string? s 'string-downcase)))
(define (%map-string f s)
  (let* ((n (string-length s)) (r (make-string n 0)))
    (let loop ((i 0))
      (if (= i n) r (begin (string-set! r i (f (string-ref s i))) (loop (+ i 1)))))))

;; Index of the first occurrence of an (ASCII) character at or after start, or #f.
(define (string-index s c . start)
  (%find-byte s (char->integer c) (if (pair? start) (car start) 0) (%length-of s 'string-index)))

;; Index of the first occurrence of string x in s, at `start' or later, or #f.
(define (string-search s x . start)
  (let ((start (if (pair? start) (car start) 0)) (end (+ (- (%length-of s 'string-search) (%length-of x 'string-search)) 1)))
    (if (= (string-length x) 0)
        (if (< start end) start #f)
        (let loop ((i start))
          (let ((i (%find-byte s (byte-ref x 0) i end)))
            (cond ((not i) #f) ((%string-at? s i x) i) (else (loop (+ i 1)))))))))

;; Without white space at both ends.
(define (string-trim s)
  (define (white? i) (char-whitespace? (string-ref s i)))
  (let loop ((start 0) (end (%length-of s 'string-trim)))
    (cond ((= start end) "")
          ((white? start) (loop (+ start 1) end))
          ((white? (- end 1)) (loop start (- end 1)))
          (else (substring s start end)))))

(define (string-prefix? x s)
  (and (<= (%length-of x 'string-prefix?) (%length-of s 'string-prefix?)) (%string-at? s 0 x)))

(define (string-suffix? x s)
  (let ((d (- (%length-of s 'string-suffix?) (%length-of x 'string-suffix?))))
    (and (>= d 0) (%string-at? s d x))))

(define (%string-at? s i x)             ; assumes that x fits
  (let ((n (string-length x)))
    (let loop ((j 0))
      (or (= j n)
          (and (eq? (byte-ref s (+ i j)) (byte-ref x j)) (loop (+ j 1)))))))

;; By bytes, which for UTF-8 is also by code points.
(define (string<? a b)
  (let ((na (string-length a)) (nb (string-length b)))
    (let loop ((i 0))
      (cond ((= i nb) #f)
            ((= i na) #t)
            (else
             (let ((x (byte-ref a i)) (y (byte-ref b i)))
               (if (eq? x y) (loop (+ i 1)) (< x y))))))))

;;; ---------------------------------------------------------------- Symbols

(define (symbol->string s) (string-copy (symbol-name s)))
(define (symbol<? a b) (string<? (symbol-name a) (symbol-name b)))

;; Concatenate symbols and strings into a symbol.
(define (symbol-append . parts)
  (string->symbol
   (string-append* (map (lambda (p) (if (symbol? p) (symbol-name p) p)) parts))))

;;; ---------------------------------------------------------------- Sorting

;; Stable merge sort: (less? a b) must be a strict order. We copy the list once
;; and then only relink its pairs.
(define (sort l less?)
  (define rest (list-copy l))           ; what remains to be taken
  (define (take n)                      ; take n > 0 elements, sorted
    (if (= n 1)
        (let ((p rest))
          (set! rest (cdr p))
          (set-cdr! p '())
          p)
        (let ((half (quotient n 2)))
          (let ((a (take half)))
            (%merge! a (take (- n half)) less?)))))
  (cond ((pair? l) (take (length l))) ((null? l) '()) (else (%trap 'sort l #f))))

;; Merge two sorted non-empty lists. When equal, elements of a go first.
(define (%merge! a b less?)
  (let ((head (cons 0 '())))
    (let loop ((tail head) (a a) (b b))
      (cond ((less? (car b) (car a))
             (set-cdr! tail b)
             (if (pair? (cdr b)) (loop b a (cdr b)) (set-cdr! b a)))
            (else
             (set-cdr! tail a)
             (if (pair? (cdr a)) (loop a (cdr a) b) (set-cdr! a b)))))
    (cdr head)))

(define (vector-sort! v less?)
  (let loop ((l (sort (%vector->list v) less?)) (i 0))
    (when (pair? l)
      (vector-set! v i (car l))
      (loop (cdr l) (+ i 1)))))

;;; ---------------------------------------------------------------- Assertions

;; Return x if it satisfies ok?, otherwise signal a type error on behalf of `who'.
(define (check-arg ok? x who) (if (ok? x) x (%trap who x #f)))

;; Keeps the whole library, for programs that find procedures by name in ways that the compiler does not see. It does
;; see a name that is computed (docs/RUNTIME.md); so this is one.
(define (export-library) (set-symbol-value! (string->symbol "%exported") #t))

;; Likewise: code evaluated later does not see the program's own variables.
(define (hide-program) (void))

;; Likewise: integers of any size, and ratios (src/exact.scm). The second is for programs
;; that run others: only the library knows such numbers.
(define (exact-numbers) (%use-exact-numbers!))
(define (exact-library) (void))
(define (%use-exact-numbers!) (void))
