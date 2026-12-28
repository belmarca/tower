;;; gambit-kernel.scm -- part of gambit.sld: what a program sees of the representation of objects: type tags, subtypes, tables of the garbage collector.
;;; The numbers are those of Gambit with two bits of tag (include/gambit.h.in, lib/_gambit#.scm).

;; ---- Objects that are only themselves
(define-same (|#!unbound2| (%named-special 'unbound2)) (missing-argument (%named-special 'missing-argument))
  (unused (%named-special 'unused)) (deleted (%named-special 'deleted)) (none-marker (%named-special 'none)))
(define (macro-unused-obj) unused)
(define (macro-deleted-obj) deleted)
(define (macro-absent-obj) absent)
(define (|##none-marker|) none-marker)

;; ---- Tags: 0 fixnum, 1 object with a subtype, 2 constants and characters, 3 pair
(define (|##type| x)
  (cond ((fixnum? x) 0) ((pair? x) 3) ((|##special?| x) 2) (else 1)))
(define (|##special?| x) (or (char? x) (boolean? x) (null? x) (special? x) (eof-object? x) (eq? x (|##void|))))
(define (|##mem-allocated?| x) (not (or (fixnum? x) (|##special?| x))))
(define (|##subtyped?| x) (eq? (|##type| x) 1))
(define specials (list #f #t '() (|##eof|) (|##void|) absent |#!unbound| |#!unbound2| |#!optional| |#!key| |#!rest| script-marker none-marker unused deleted missing-argument))
(define (|##type-cast| x type)            ; the word of x as a fixnum
  (cond ((fixnum? x) x) ((char? x) (char->integer x))
        ((|##special?| x) (let loop ((l specials) (n -1)) (if (eq? (car l) x) n (loop (cdr l) (- n 1)))))
        (else (hash-by-identity x))))
(define (|##c-code| text) 2)              ; asked for once, for the number of bits of a tag
(define-syntax define-numbers
  (syntax-rules () ((_ (name n) ...) (begin (define (name) n) ...))))
(define-numbers
  (macro-subtype-vector 0) (macro-subtype-pair 1) (macro-subtype-ratnum 2) (macro-subtype-cpxnum 3) (macro-subtype-structure 4) (macro-subtype-boxvalues 5)
  (macro-subtype-symbol 8) (macro-subtype-keyword 9) (macro-subtype-frame 10) (macro-subtype-continuation 11) (macro-subtype-promise 12) (macro-subtype-weak 13)
  (macro-subtype-procedure 14) (macro-subtype-return 15) (macro-subtype-foreign 18) (macro-subtype-string 19) (macro-subtype-s8vector 20) (macro-subtype-u8vector 21)
  (macro-subtype-s16vector 22) (macro-subtype-u16vector 23) (macro-subtype-s32vector 24) (macro-subtype-u32vector 25) (macro-subtype-f32vector 26)
  (macro-subtype-s64vector 27) (macro-subtype-u64vector 28) (macro-subtype-f64vector 29) (macro-subtype-flonum 30) (macro-subtype-bignum 31)
  (macro-type-fixnum 0) (macro-max-fixnum32 536870911) (|##greatest-fixnum| |##max-fixnum|))
(define (|##subtype| x)
  (cond ((|##structure?| x) 4) ((vector? x) 0) ((string? x) 19) ((symbol? x) 8) ((keyword? x) 9) ((procedure? x) 14) ((or (box? x) (|##values?| x)) 5) ((bytevector? x) 21) ((f64vector? x) 29) ((number-vector? x) (number-vector-kind x))
        ((number? x) (cond ((not (real? x)) 3) ((inexact? x) 30) ((integer? x) 31) (else 2))) ((promise? x) 12) ((continuation? x) 11) ((pair? x) 1) (else 18)))
(define (|##closure?| x) (procedure? x))
(define-syntax macro-number-dispatch
  (syntax-rules ()
    ((_ x other fixnum bignum ratnum flonum cpxnum)
     (cond ((fixnum? x) fixnum) ((not (number? x)) other) ((not (real? x)) cpxnum) ((inexact? x) flonum) ((integer? x) bignum) (else ratnum)))))
(define-same (macro-ratnum-numerator numerator) (macro-ratnum-denominator denominator) (macro-cpxnum-real real-part) (macro-cpxnum-imag imag-part))
(define (|##fleqv?-hash| x) (hash x))
(define (eqv?-hash x) (if (number? x) (hash x) (hash-by-identity x)))

;; ---- Fixnums: the results that may not fit are #f
(define-syntax define-checked
  (syntax-rules () ((_ (name op) ...) (begin (define (name a b) (let ((n (op a b))) (and (fixnum? n) n))) ...))))
(define-checked (|##fx+?| +) (|##fx-?| -) (|##fx*?| *))
(define (|##fxpositive?| a) (|##fx>| a 0))
(define (fxnot a) (if (fixnum? a) (|##fx-| -1 a) (all-fixnums 'fxnot a)))
(define (|##fxnot| a) (- -1 a))
(define (fxmax a . l) (apply all-fixnums 'fxmax a l) (apply max a l))
(define (exact-integer who x arguments i) (if (not (and (number? x) (exact? x) (integer? x))) (raise-type-error 'EXACT-INTEGER who arguments i)))
(define (integer-length n)
  (exact-integer 'integer-length n (list n) 1)
  (let loop ((n (if (< n 0) (- -1 n) n)) (k 0)) (if (= n 0) k (loop (quotient n 2) (+ k 1)))))

;; ---- Lists
(define (identity x) x)
(define (filter f l)
  (if (not (list-like? l)) (raise-type-error 'LIST 'filter (list f l) 2))
  (let loop ((l l) (r '())) (if (pair? l) (loop (cdr l) (if (f (car l)) (cons (car l) r) r)) (reverse r))))
(define (drop l k) (list-tail l k))
(define (reverse! l) (reverse l))
;; What Gambit puts there if nobody says what
(define (n:make-vector n . fill) (make-vector n (if (pair? fill) (car fill) 0)))
(define (n:make-list n . fill) (make-list n (if (pair? fill) (car fill) 0)))
(define (n:make-string n . fill) (make-string n (if (pair? fill) (car fill) #\x0)))
(define (append-reverse a b) (if (pair? a) (append-reverse (cdr a) (cons (car a) b)) b))
(define (cons* a . l) (let loop ((a a) (l l)) (if (null? l) a (cons a (loop (car l) (cdr l))))))
(define (|##last-pair| l) (if (pair? (cdr l)) (|##last-pair| (cdr l)) l))
(define (|##iota| n . l)
  (let ((start (if (pair? l) (car l) 0)) (step (if (and (pair? l) (pair? (cdr l))) (cadr l) 1)))
    (let loop ((i (- n 1)) (r '())) (if (< i 0) r (loop (- i 1) (cons (+ start (* i step)) r))))))

(define (iota n . l) (if (and (fixnum? n) (< n 0)) (apply out-of-range 1 'iota n l)) (apply |##iota| n l))
(define (last l) (if (pair? (cdr l)) (last (cdr l)) (car l)))
(define (list-sort less? l)               ; a stable merge
  (if (not (procedure? less?)) (raise-type-error 'PROCEDURE 'list-sort (list less? l) 1))
  (define (merge a b)
    (let loop ((a a) (b b) (r '()))
      (cond ((null? a) (append-reverse r b)) ((null? b) (append-reverse r a)) ((less? (car b) (car a)) (loop a (cdr b) (cons (car b) r))) (else (loop (cdr a) b (cons (car a) r))))))
  (define (sort l n)
    (if (< n 2) (if (= n 0) '() (list (car l))) (let ((h (quotient n 2))) (merge (sort l h) (sort (list-tail l h) (- n h))))))
  (sort l (length l)))
(define (list-sort! less? l) (list-sort less? l))

;; ---- Several values: a box is one value for `##values-length', as in Gambit
(define (|##values-length| x) (if (box? x) 1 (count-words x)))
(define (|##values-ref| x i) (|##vector-ref| x i))
(define (|##values->list| x) (|##vector->list| x))
(define (|##structure-type-set!| x type) (|##vector-set!| x 0 type))
(define (|##f64vector-ref| v i) (f64vector-ref v i))
(define (|##vector-cas!| v i new old)     ; the threads of Tower take turns, but not here
  (let ((x (|##vector-ref| v i))) (if (eq? x old) (|##vector-set!| v i new)) x))
(define (|##force-out-of-line| p) (force p))
(define (|##dynamic-wind| before during after) (dynamic-wind before during after))
(define (|##call-with-current-continuation| f) (call/cc f))

;; ---- Tables of the garbage collector: tables for eq?. Keys are kept: they are not weak.
(define-record-type gcht (make-gcht table flags) gcht? (table gcht-table) (flags macro-gc-hash-table-flags))
(define-numbers (macro-gc-hash-table-flag-weak-keys 1) (macro-gc-hash-table-flag-weak-vals 2) (macro-gc-hash-table-flag-mem-alloc-keys 16) (macro-gc-hash-table-flag-need-rehash 32))
(define (|##gc-hash-table-allocate| size flags loads) (make-gcht (make-hash-table eq?) flags))
(define (|##gc-hash-table-ref| t k) (hash-table-ref/default (gcht-table t) k unused))
(define (|##gc-hash-table-set!| t k v)    ; #f: there was room
  (if (eq? v absent) (hash-table-delete! (gcht-table t) k) (hash-table-set! (gcht-table t) k v))
  #f)
(define (|##gc-hash-table-for-each| f t) (hash-table-walk (gcht-table t) f))
(define (|##gc-hash-table-resize!| t loads) t)
(define (|##gc-hash-table-rehash!| old new) new)
(define (macro-gc-hash-table-count t) (hash-table-size (gcht-table t)))
(define (macro-table-flags t) 0)
(define (macro-table-hash t) (option hash: (table-options t) #f))
(define (macro-table-test t) (option test: (table-options t) equal?))
(define (macro-table-loads t) '#(.45 .63 .9))
(define (macro-table-init t) (option init: (table-options t) absent))

;; ---- Gambit's take any number of arguments; two are the usual case, and sums of three must not make a list, either. What is above and in the other
;; files calls those that take two.
(define-syntax define-tests-of-many
  (syntax-rules () ((_ check (name who test) ...) (begin (define name (case-lambda ((a b) (test a b)) ((a) (check 'who a)) (() #t) ((a b . l) (apply check 'who a b l) (and (test a b) (apply name b l))))) ...))))
(define (unchecked who . l) #t)
(define-tests-of-many all-fixnums (n:fx= fx= fx=) (n:fx< fx< fx<) (n:fx> fx> fx>) (n:fx<= fx<= fx<=) (n:fx>= fx>= fx>=))
(define-tests-of-many unchecked (|n:##fx=| |##fx=| |##fx=|) (|n:##fx<| |##fx<| |##fx<|) (|n:##fx>| |##fx>| |##fx>|) (|n:##fx<=| |##fx<=| |##fx<=|) (|n:##fx>=| |##fx>=| |##fx>=|) (|n:##fl>| |##fl>| |##fl>|))
(define-syntax define-sums-of-many
  (syntax-rules () ((_ check (name who op zero) ...) (begin (define name (case-lambda ((a b) (op a b)) ((a b c) (op (op a b) c)) ((a) (check 'who a) a) (() zero) ((a b . l) (apply check 'who a b l) (apply name (op a b) l)))) ...))))
(define-sums-of-many all-fixnums (n:fx+ fx+ checked+ 0) (n:fx* fx* checked* 1) (n:fxand fxand fxand -1) (n:fxior fxior fxior 0) (n:fxxor fxxor fxxor 0))
(define-sums-of-many unchecked (|n:##fx+| |##fx+| |##fx+| 0) (|n:##fx*| |##fx*| |##fx*| 1) (|n:##fxand| |##fxand| |##fxand| -1) (|n:##fxior| |##fxior| |##fxior| 0) (|n:##fxxor| |##fxxor| |##fxxor| 0))
(define-syntax define-differences-of-many
  (syntax-rules () ((_ check (name who op) ...) (begin (define name (case-lambda ((a b) (op a b)) ((a) (check 'who a) (op 0 a)) ((a b . l) (apply check 'who a b l) (apply name (op a b) l)))) ...))))
(define-differences-of-many all-fixnums (n:fx- fx- checked-))
(define-differences-of-many unchecked (|n:##fx-| |##fx-| |##fx-|))
(define (fxmin a . l) (apply all-fixnums 'fxmin a l) (apply min a l))
(define (|##fxmin| a . l) (apply min a l))
