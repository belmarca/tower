;;; gambit-vectors.scm -- part of gambit.sld: vectors of numbers, and what only loaded files ask for.

;; u8vectors are bytevectors, and f64vectors are Tower's. Of the others the library of Gerbil has literals, and little else: each is
;; a record of its subtype and an ordinary vector. An element of an f32vector is a flonum that is not rounded.
(define-record-type number-vector (new-number-vector kind elements) number-vector? (kind number-vector-kind) (elements number-vector-elements))
(define (number-vector-of? x kind) (and (number-vector? x) (= (number-vector-kind x) kind)))
(define (elements-of x kind) (if (number-vector-of? x kind) (number-vector-elements x) (error "not a vector of this type of numbers:" x)))
(define (element x low high)
  (cond ((if low (and (number? x) (exact? x) (integer? x) (<= low x high)) (flonum? x)) x)
        (else (error "not a number for this type of vector:" x))))
(define-syntax define-number-vectors
  (syntax-rules ()
    ((_ begins-of readers (kind begins low high is? is2? new new2 make make2 length length2 ref ref2 set set2 from-list from-list2 to-list to-list2) ...)
     (begin
       (define (begins-of x) (case (number-vector-kind x) ((kind) begins) ...))
       (begin
         (define (is? x) (number-vector-of? x kind))
         (define (from-list l) (new-number-vector kind (list->vector (map (lambda (x) (element x low high)) l))))
         (define (new . l) (from-list l))
         (define (make n . fill) (new-number-vector kind (make-vector n (element (cond ((pair? fill) (car fill)) (low 0) (else 0.)) low high))))
         (define (length x) (vector-length (elements-of x kind)))
         (define (ref x i) (vector-ref (elements-of x kind) i))
         (define (set x i y) (vector-set! (elements-of x kind) i (element y low high)))
         (define (to-list x) (vector->list (elements-of x kind)))
         (define-same (is2? is?) (new2 new) (make2 make) (length2 length) (ref2 ref) (set2 set) (from-list2 from-list) (to-list2 to-list))) ...
       (define readers (list (cons begins from-list) ...))))))
(define-number-vectors number-vector-begins number-vector-readers
  (20 "#s8(" -128 127
    s8vector? |##s8vector?| s8vector |##s8vector| make-s8vector |##make-s8vector| s8vector-length |##s8vector-length| s8vector-ref |##s8vector-ref| s8vector-set! |##s8vector-set!| list->s8vector |##list->s8vector| s8vector->list |##s8vector->list|)
  (22 "#s16(" -32768 32767
    s16vector? |##s16vector?| s16vector |##s16vector| make-s16vector |##make-s16vector| s16vector-length |##s16vector-length| s16vector-ref |##s16vector-ref| s16vector-set! |##s16vector-set!| list->s16vector |##list->s16vector| s16vector->list |##s16vector->list|)
  (23 "#u16(" 0 65535
    u16vector? |##u16vector?| u16vector |##u16vector| make-u16vector |##make-u16vector| u16vector-length |##u16vector-length| u16vector-ref |##u16vector-ref| u16vector-set! |##u16vector-set!| list->u16vector |##list->u16vector| u16vector->list |##u16vector->list|)
  (24 "#s32(" -2147483648 2147483647
    s32vector? |##s32vector?| s32vector |##s32vector| make-s32vector |##make-s32vector| s32vector-length |##s32vector-length| s32vector-ref |##s32vector-ref| s32vector-set! |##s32vector-set!| list->s32vector |##list->s32vector| s32vector->list |##s32vector->list|)
  (25 "#u32(" 0 4294967295
    u32vector? |##u32vector?| u32vector |##u32vector| make-u32vector |##make-u32vector| u32vector-length |##u32vector-length| u32vector-ref |##u32vector-ref| u32vector-set! |##u32vector-set!| list->u32vector |##list->u32vector| u32vector->list |##u32vector->list|)
  (26 "#f32(" #f #f
    f32vector? |##f32vector?| f32vector |##f32vector| make-f32vector |##make-f32vector| f32vector-length |##f32vector-length| f32vector-ref |##f32vector-ref| f32vector-set! |##f32vector-set!| list->f32vector |##list->f32vector| f32vector->list |##f32vector->list|)
  (27 "#s64(" -9223372036854775808 9223372036854775807
    s64vector? |##s64vector?| s64vector |##s64vector| make-s64vector |##make-s64vector| s64vector-length |##s64vector-length| s64vector-ref |##s64vector-ref| s64vector-set! |##s64vector-set!| list->s64vector |##list->s64vector| s64vector->list |##s64vector->list|)
  (28 "#u64(" 0 18446744073709551615
    u64vector? |##u64vector?| u64vector |##u64vector| make-u64vector |##make-u64vector| u64vector-length |##u64vector-length| u64vector-ref |##u64vector-ref| u64vector-set! |##u64vector-set!| list->u64vector |##list->u64vector| u64vector->list |##u64vector->list|))

;; ---- Only loaded files ask for these.
(define-same
  (|##string-copy| string-copy) (|##string->number| string->number) (|##string-downcase| string-downcase) (|##string-upcase| string-upcase)
  (|##string->list| string->list) (|##string-ci=?| string-ci=?) (|##string>?| string>?) (|##string<=?| string<=?) (|##string>=?| string>=?)
  (|##integer->char| integer->char) (|##char<?| char<?) (|##char>?| char>?) (|##char-ci=?| char-ci=?) (|##char-upcase| char-upcase)
  (|##char-downcase| char-downcase) (|##char-foldcase| char-foldcase) (|##assoc| assoc) (|##assq| assq) (|##assv| assv) (|##member| member) (|##memv| memv)
  (|##reverse| reverse) (|##map| map) (|##for-each| for-each) (|##list->vector| list->vector) (|##vector-copy| vector-copy) (|##set-box!| set-box!)
  (|##fxnegative?| fxnegative?) (|##fxmin| fxmin) (|##u8vector?| u8vector?) (|##u8vector-ref| u8vector-ref) (|##u8vector-set!| u8vector-set!)
  (|##subvector-move!| subvector-move!) (|##f64vector?| f64vector?) (|##f64vector-length| f64vector-length) (|##call-with-values| call-with-values))
(define (fxarithmetic-shift-right n k) (fxarithmetic-shift n (- k)))
(define (|##fxeven?| n) (even? n))
(define (|##fxodd?| n) (odd? n))
(define (bit-set? k n) (odd? (arithmetic-shift n (- k))))
(define (subu8vector b start end) (bytevector-copy b start end))
(define (|##u8vector-copy| b . range) (apply bytevector-copy b range))
(define (u8vector-append . l) (apply bytevector-append l))
(define (list->u8vector l) (apply bytevector l))
(define (u8vector->list b) (let loop ((i (- (bytevector-length b) 1)) (l '())) (if (< i 0) l (loop (- i 1) (cons (bytevector-u8-ref b i) l)))))
(define (subu8vector-move! from start end to at) (bytevector-copy! to at from start end))
(define (substring-move! from start end to at) (string-copy! to at from start end))
(define (subvector v start end) (vector-copy v start end))
(define-same (|##fxarithmetic-shift-right| fxarithmetic-shift-right) (|##fxarithmetic-shift-left| fxarithmetic-shift-left) (|##subu8vector| subu8vector)
  (|##u8vector-append| u8vector-append) (|##subu8vector-move!| subu8vector-move!))
(define (|##port-name| port) (if (source? port) (source-name port) #f))
(define (|##port-name->container| name) name)
(define (|##make-filepos| line column offset) (+ line (* column 65536)))
(define (|##make-locat| container start end) (vector container start (or end start)))
