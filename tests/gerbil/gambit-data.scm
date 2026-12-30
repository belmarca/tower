;;; gambit-data.scm -- part of gambit.sld: fixnums, constants, keywords, structures, several values, tables.

;; ---- The names with ##: the operation without a check. Those that are not renamed core operations are ordinary procedures here.
(define-syntax define-same
  (syntax-rules () ((_ (new old) ...) (begin (define new old) ...))))
(define (|##pair?| x) (pair? x))
(define (|##null?| x) (null? x))
(define (|##eq?| a b) (eq? a b))
(define (|##not| x) (not x))
(define (|##cons| a b) (cons a b))
(define (|##vector?| x) (vector? x))
(define (|##procedure?| x) (procedure? x))
(define (|##string?| x) (string? x))
(define (|##symbol?| x) (symbol? x))
(define (|##number?| x) (number? x))
(define (|##fixnum?| x) (fixnum? x))
(define (|##cadr| x) (|##car| (|##cdr| x)))
(define (|##length| l) (let loop ((l l) (n 0)) (if (pair? l) (loop (|##cdr| l) (|##fx+| n 1)) n)))
(define (|##list-tail| l k) (if (eq? k 0) l (|##list-tail| (|##cdr| l) (|##fx-| k 1))))
(define |##apply| apply)
(define (|##memq| x l) (memq x l))
(define (|##eqv?| a b) (eqv? a b))
(define-same (|##list| list) (|##append| append) (|##vector| vector))
(define |##make-vector| (case-lambda ((n) (make-vector n 0)) ((n x) (make-vector n x))))
(define (no-vector? x) #f)                ; s8vector? and other types that Tower does not have
(define (u8vector? x) (bytevector? x))
(define (u8vector-length x) (bytevector-length x))
(define (u8vector-ref x i) (bytevector-u8-ref x i))
(define (u8vector-set! x i y) (bytevector-u8-set! x i y))
(define-same (u8vector bytevector) (make-u8vector make-bytevector))

;; ---- Fixnums
(define-syntax define-fixnum-tests
  (syntax-rules ()
    ((_ (name op) ...)
     (begin (define (name a b) (if (and (fixnum? a) (fixnum? b)) (op a b) (not-fixnums 'name a b))) ...))))
(define (not-fixnums who a b) (raise-type-error 'FIXNUM who (list a b) (if (fixnum? a) 2 1)))
(define-fixnum-tests (fx= |##fx=|) (fx< |##fx<|) (fx> |##fx>|) (fx<= |##fx<=|) (fx>= |##fx>=|) (fxand |##fxand|) (fxior |##fxior|))
(define (fxzero? a) (fx= a 0))
(define (|##fxzero?| a) (eq? a 0))
(define (fxpositive? a) (fx> a 0))
(define (fxnegative? a) (fx< a 0))
;; The usual case first, and small enough to be inlined: fixnums, a positive divisor, few bits.
(define (|##fxquotient| a b) (%fxquotient a b))
(define (|##fxremainder| a b) (%fxremainder a b))
(define (fxquotient a b) (if (and (fixnum? a) (fixnum? b) (|##fx>| b 0)) (|##fxquotient| a b) (quotient a b)))
(define (fxremainder a b) (if (and (fixnum? a) (fixnum? b) (|##fx>| b 0)) (%fxremainder a b) (remainder a b)))
(define (fxmodulo a b) (if (and (fixnum? a) (fixnum? b) (|##fx>=| a 0) (|##fx>| b 0)) (%fxremainder a b) (modulo a b)))
(define (|##fxmodulo| a b) (fxmodulo a b))
(define (fxarithmetic-shift-left n k) (if (and (fixnum? n) (fixnum? k)) (shift-left n k) (fxarithmetic-shift n k)))
(define (fxarithmetic-shift n k) (if (>= k 0) (shift-left n k) (shift-right n (- k))))
(define (|##fxarithmetic-shift| n k) (fxarithmetic-shift n k))
(define (|##fxbit-set?| i n) (odd? (shift-right n i)))
(define (|##fl>| a b) (> a b))
(define |##max-fixnum| 1152921504606846975)     ; ours have a bit less than Gambit's
(define |##min-fixnum| -1152921504606846976)

;; ---- Objects that are only themselves
(define-record-type special (make-special name) special? (name special-name))
(define |#!key| (make-special "#!key"))
(define |#!rest| (make-special "#!rest"))
(define |#!optional| (make-special "#!optional"))
(define |#!unbound| (make-special "#!unbound"))
(define absent (make-special "#!absent"))
(define (|##absent-object|) absent)
(define script-marker (make-special "#!script"))
(define (|##script-marker|) script-marker)
(define-record-type box-type (box value) box? (value unbox set-box!))


;; ---- Symbols and keywords
;; Their hash has to be Gambit's: the compiler of Gerbil makes tables from it for `case'. It is that of Fowler, Noll and Vo, FNV-1a with 32 bits (public domain), of
;; the characters, of which Gambit keeps 29 bits. Bytes are characters if they are ASCII.
(define (hash-step h c) (|##fxand| (|##fx*| (|##fxxor| h c) 16777619) 4294967295))
(define (hash-of-bytes b)
  (let ((n (bytevector-length b)))
    (let loop ((i 0) (h 2166136261))
      (if (|##fx=| i n) (|##fxand| h 536870911)
          (let ((c (bytevector-u8-ref b i)))
            (if (|##fx<| c 128) (loop (|##fx+| i 1) (hash-step h c)) (hash-of-text (utf8->string b))))))))
(define (hash-of-text s)
  (let ((n (string-length s)))
    (let loop ((i 0) (h 2166136261)) (if (|##fx=| i n) (|##fxand| h 536870911) (loop (|##fx+| i 1) (hash-step h (char->integer (string-ref s i))))))))
(define-record-type keyword (make-keyword name hash) keyword? (name keyword->string) (hash keyword-hash))
(define keywords (make-hash-table string=?))
(define (string->keyword s)
  (or (hash-table-ref/default keywords s #f)
      (let* ((s (string-copy s)) (k (make-keyword s (hash-of-text s)))) (hash-table-set! keywords s k) k)))
(define (string->uninterned-keyword s) (make-keyword s (hash-of-text s)))
(define (uninterned-keyword? x) (and (keyword? x) (not (eq? x (hash-table-ref/default keywords (keyword->string x) #f)))))
(define (string->uninterned-symbol s . hash) (tower:make-symbol (string->utf8 s)))
(define (uninterned-symbol? x) (and (symbol? x) (not (eq? x (string->symbol (symbol->string x))))))
(define gensym-count -1)
(define (gensym . prefix)
  (set! gensym-count (+ gensym-count 1))
  (string->uninterned-symbol (string-append (if (pair? prefix) (symbol->string (car prefix)) "g") (r7:number->string gensym-count))))
;; Gerbil's tables ask for it again and again; so the last symbol with this hash of ours is kept, and its hash in Gambit. One pair, so that threads see both.
(define known-hashes (make-vector 4096 '(#f . #f)))
(define (symbol-hash s)
  (let* ((i (|##fxand| (tower:symbol-hash s) 4095)) (known (vector-ref known-hashes i)))
    (if (eq? (|##car| known) s) (|##cdr| known)
        (let ((h (hash-of-bytes (symbol-name s)))) (vector-set! known-hashes i (cons s h)) h))))
(define known-strings (make-vector 4096 '(#f . #f)))
(define (symbol->string s)               ; the same string each time, as in Gambit
  (if (not (symbol? s)) (r7:symbol->string s)
      (let* ((i (|##fxand| (tower:symbol-hash s) 4095)) (known (vector-ref known-strings i)))
        (if (eq? (|##car| known) s) (|##cdr| known)
            (let ((string (r7:symbol->string s))) (vector-set! known-strings i (cons s string)) string)))))
(define (|##symbol-hash| s) (if (symbol? s) (symbol-hash s) (keyword-hash s)))
(define (eq?-hash x) (hash-by-identity x))
(define (equal?-hash x) (hash x))

;; ---- Structures. The type of types is its own type.
(define |##structure|                    ; without a list, up to 8 fields
  (case-lambda
    ((t a) (%record t a))
    ((t a b) (%record t a b))
    ((t a b c) (%record t a b c))
    ((t a b c d) (%record t a b c d))
    ((t a b c d e) (%record t a b c d e))
    ((t a b c d e f) (%record t a b c d e f))
    ((t a b c d e f g) (%record t a b c d e f g))
    ((t a b c d e f g h) (%record t a b c d e f g h))
    ((type . fields) (apply %record type fields))))
(define |##type-type| (%record #f '|##type-5| 'type 8 #f '#(id 1 #f name 5 #f flags 5 #f super 5 #f fields 5 #f)))
(|##vector-set!| |##type-type| 0 |##type-type|)
(define (|##type-id| t) (|##vector-ref| t 1))
(define (|##type-name| t) (|##vector-ref| t 2))
(define (|##type-flags| t) (|##vector-ref| t 3))
(define (|##type-super| t) (|##vector-ref| t 4))
(define (|##type-fields| t) (|##vector-ref| t 5))
(define-host (count-words (x any)) int (c "(int)(((unsigned long *)(x - 2))[0] >> 16)"))
(define-host (set-kind (x any) (kind int)) any
  (c "((unsigned long *)(x - 2))[0] = (((unsigned long *)(x - 2))[0] & ~0xFF00UL) | (unsigned long)kind << 8;" "return x;"))
(define-host (kind-of (x any)) int (c "(x & 7) == 2 ? ((unsigned char *)(x - 2))[1] : 0"))
(define-syntax gambit-structure?         ; is the record x one of Gambit's? Then its type has a type, too; our descriptors have #f there
  (syntax-rules () ((_ x) (let ((t (|##vector-ref| x 0))) (and (tower:record? t) (|##vector-ref| t 0) #t)))))
(define (|##structure?| x) (and (tower:record? x) (gambit-structure? x)))
(define (|##structure-type| x) (|##vector-ref| x 0))
(define (|##structure-length| x) (count-words x))
(define (|##make-structure| type n) (%make-record type (- n 1)))      ; n words with the type, all #f
(define (|##structure-copy| x)
  (let* ((n (count-words x)) (s (%make-record (|##vector-ref| x 0) (- n 1))))
    (let loop ((i 1)) (if (< i n) (begin (|##vector-set!| s i (|##vector-ref| x i)) (loop (+ i 1))) s))))
;; Is x of the type that has this name? Nearly always it is, so the names are compared first. In a descriptor of Tower's the name of the record is at the same place;
;; none is called like a type of Gerbil's (mop.ss#object::t). But what comes behind it is something else, so only a type of Gambit's is asked for the one above it.
(define-syntax type-of-record (syntax-rules () ((_ x) (|##vector-ref| x 0))))       ; a record; or #f, if x is a descriptor of ours
(define (|##structure-instance-of?| x id)
  (and (tower:record? x) (let ((t (type-of-record x))) (and t (or (eq? (|##type-id| t) id) (and (|##vector-ref| t 0) (above? t id)))))))
(define (above? t id) (let ((t (|##type-super| t))) (and t (or (eq? (|##type-id| t) id) (above? t id)))))
(define (|##structure-direct-instance-of?| x id) (and (tower:record? x) (let ((t (type-of-record x))) (and t (eq? (|##type-id| t) id)))))
(define (|##type?| x) (|##structure-instance-of?| x (|##type-id| |##type-type|)))
(define (|##unchecked-structure-ref| x i type who) (|##vector-ref| x i))
(define (|##unchecked-structure-set!| x v i type who) (|##vector-set!| x i v))
;; The type itself first: that is nearly always what it is.
(define (|##structure-ref| x i type who)
  (if (or (and (tower:record? x) (eq? (|##vector-ref| x 0) type)) (|##structure-instance-of?| x (|##type-id| type))) (|##vector-ref| x i) (raise-type-error type who (list x) 1)))
(define (|##structure-set!| x v i type who)
  (if (or (and (tower:record? x) (eq? (|##vector-ref| x 0) type)) (|##structure-instance-of?| x (|##type-id| type))) (|##vector-set!| x i v) (raise-type-error type who (list x v) 1)))
(define (|##direct-structure-ref| x i type who)
  (if (or (and (tower:record? x) (eq? (|##vector-ref| x 0) type)) (|##structure-direct-instance-of?| x (|##type-id| type))) (|##vector-ref| x i) (raise-type-error type who (list x) 1)))
(define (|##direct-structure-set!| x v i type who)
  (if (or (and (tower:record? x) (eq? (|##vector-ref| x 0) type)) (|##structure-direct-instance-of?| x (|##type-id| type))) (|##vector-set!| x i v) (raise-type-error type who (list x v) 1)))

;; ---- Several values
(define values
  (case-lambda
    ((x) x)
    ((x y) (set-kind (vector x y) 8))
    ((x y z) (set-kind (vector x y z) 8))
    (l (set-kind (list->vector l) 8))))
(define (|##values?| x) (eq? (kind-of x) 8))
(define (|##vector-length| x) (count-words x))
(define (|##vector->list| x)
  (let loop ((i (- (count-words x) 1)) (l '())) (if (< i 0) l (loop (- i 1) (cons (|##vector-ref| x i) l)))))
(define (call-with-values producer consumer)
  (let ((x (producer)))
    (if (|##values?| x)
        (case (count-words x)            ; without a list, nearly always
          ((2) (consumer (|##vector-ref| x 0) (|##vector-ref| x 1)))
          ((3) (consumer (|##vector-ref| x 0) (|##vector-ref| x 1) (|##vector-ref| x 2)))
          (else (apply consumer (|##vector->list| x))))
        (consumer x))))

;; ---- Equality: structures, too, by their fields, unless their type says that they are only equal to themselves. Bit 0 of the flags: opaque;
;; bit 2 of those of a field: it does not count. Structures refer to each other in circles, and share parts. So, as Tower's own `equal?' does, we count
;; steps, and when they are used up, remember what has been compared: a table of sets of objects taken as equal (Adams and Dybvig, "Efficient
;; Nondestructive Equality Checking for Trees and Graphs", 2008).
(define (equal? a b)
  (cond ((eq? a b) #t)
        ((or (pair? a) (vector? a) (box? a) (|##structure?| a)) (same-graph? a b))
        (else (r7:equal? a b))))
(define (same-graph? a b)
  (let ((steps 1000) (sets #f))
    (define (root x) (let ((up (hash-table-ref/default sets x #f))) (if up (let ((r (root up))) (if (not (eq? r up)) (hash-table-set! sets x r)) r) x)))
    (define (seen? a b)                    ; are they being compared already? From now on, they are
      (cond ((> steps 0) (set! steps (- steps 1)) #f)
            (else (if (not sets) (set! sets (make-hash-table eq?)))
                  (let ((a (root a)) (b (root b))) (or (eq? a b) (begin (hash-table-set! sets a b) #f))))))
    (define (same? a b)
      (cond ((eq? a b) #t)
            ((pair? a) (and (pair? b) (or (seen? a b) (and (same? (car a) (car b)) (same? (cdr a) (cdr b))))))
            ((vector? a) (and (vector? b) (= (vector-length a) (vector-length b))
                              (or (seen? a b)
                                  (let loop ((i 0)) (or (= i (vector-length a)) (and (same? (vector-ref a i) (vector-ref b i)) (loop (+ i 1))))))))
            ((box? a) (and (box? b) (or (seen? a b) (same? (unbox a) (unbox b)))))
            ((|##structure?| a)
             (let ((t (|##structure-type| a)))
               (and (|##structure?| b) (eq? (|##type-id| t) (|##type-id| (|##structure-type| b))) (= (|##fxand| (|##type-flags| t) 1) 0)
                    (or (seen? a b) (and (same-fields? a b t) #t)))))
            (else (r7:equal? a b))))
    (define (same-fields? a b t)           ; #f, or the index after the last field of type t
      (let* ((super (|##type-super| t)) (start (if super (same-fields? a b super) 1)) (fields (|##type-fields| t)) (n (vector-length fields)))
        (and start
             (let loop ((i start) (k 0))
               (cond ((= k n) i)
                     ((or (= (|##fxand| (vector-ref fields (+ k 1)) 4) 4) (same? (|##vector-ref| a i) (|##vector-ref| b i))) (loop (+ i 1) (+ k 3)))
                     (else #f))))))
    (same? a b)))
(define (|##equal?| a b) (equal? a b))
(define (all-fields t)                    ; ((name flags) ...), those of the supertypes first
  (append (if (|##type-super| t) (all-fields (|##type-super| t)) '())
          (let loop ((l (vector->list (|##type-fields| t)))) (if (null? l) '() (cons (list (car l) (cadr l)) (loop (cdddr l)))))))

;; ---- Promises: r7:force returns what is no promise
(define (force x) (r7:force x))
(define (|##make-delay-promise| thunk) (delay (thunk)))

;; ---- The types of Gambit's own structures: gambit-types.scm has them.
(define-syntax define-types
  (syntax-rules ()
    ((_ (name id type flags super fields) ...)
     (begin (define name (let ((t #f)) (lambda () (if (not t) (set! t (|##structure| |##type-type| 'id 'type flags super 'fields))) t))) ...))))
(include "gambit-types.scm")

;; Tables, threads and mutexes are structures of these types, as programs ask for their class. (define-own-structure type (make field ...) test? (field index get set) ...)
(define-syntax define-own-structure
  (syntax-rules ()
    ((_ type (make field ...) test? (index get set) ...)
     (begin (define (make field ...) (%record (type) field ...))
            (define (test? x) (and (|##structure?| x) (eq? (|##vector-ref| x 0) (type))))
            (define (get x) (|##vector-ref| x index)) ...
            (define (set x v) (|##vector-set!| x index v)) ...))))

;; ---- Tables: those of SRFI 69. A structure as a key of `equal?' is found only if it is the same one: there is no hash function for it.
(define-own-structure macro-type-table (new-table hash-table options) table? (1 hash-table-of set-hash-table-of!) (2 table-options set-table-options!))
(define missing (list 'missing))
(define (option name options default)
  (cond ((null? options) default) ((eq? (car options) name) (cadr options)) (else (option name (cddr options) default))))
(define test: (string->keyword "test"))
(define hash: (string->keyword "hash"))
(define init: (string->keyword "init"))
(define (make-table . options) (new-table (table-by options) options))
(define (table-by options)
  (let ((test (option test: options r7:equal?)) (hash (option hash: options #f)))
    (if (pair? options) (if (not (eq? (option init: options missing) missing)) (error "make-table: init: is missing")))
    (cond ((eq? test eq?) (make-hash-table eq?))
          ((eq? test eqv?) (make-hash-table eqv?))
          ((or (eq? test equal?) (eq? test r7:equal?)) (make-hash-table r7:equal?))
          ((eq? test string=?) (make-hash-table string=?))
          (hash (make-hash-table test hash))
          (else (error "make-table: a test without a hash function")))))
(define table-ref
  (case-lambda
    ((t k default) (hash-table-ref/default (hash-table-of t) k default))
    ((t k) (let ((v (hash-table-ref/default (hash-table-of t) k missing)))
             (if (eq? v missing) (raise (make-gambit-exception 'unbound-key-exception 'procedure 'table-ref 'arguments (list t k))) v)))))
(define table-set!
  (case-lambda ((t k v) (hash-table-set! (hash-table-of t) k v)) ((t k) (hash-table-delete! (hash-table-of t) k))))
(define (table-length t) (hash-table-size (hash-table-of t)))
(define (table-for-each f t) (hash-table-walk (hash-table-of t) f))
(define (table-search f t)                ; the first result that is true
  (r7:call/cc (lambda (return) (hash-table-walk (hash-table-of t) (lambda (k v) (let ((x (f k v))) (if x (return x))))) #f)))
(define (table-copy t) (new-table (hash-table-copy (hash-table-of t)) (table-options t)))
(define (table->list t) (hash-table->alist (hash-table-of t)))
(define (list->table l . options)
  (let ((t (apply make-table options))) (for-each (lambda (p) (if (eq? (hash-table-ref/default (hash-table-of t) (car p) missing) missing) (table-set! t (car p) (cdr p)))) l) t))
(define (table-merge! t from . theirs?)
  (hash-table-walk (hash-table-of from) (lambda (k v) (if (or (and (pair? theirs?) (car theirs?)) (eq? (hash-table-ref/default (hash-table-of t) k missing) missing)) (hash-table-set! (hash-table-of t) k v))))
  t)
(define (table-merge t from . theirs?) (apply table-merge! (table-copy t) from theirs?))
