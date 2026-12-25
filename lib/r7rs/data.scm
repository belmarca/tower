;;; data.scm -- equivalence, lists, vectors, bytevectors, and tables of objects.

;;; ---------------------------------------------------------------- Tables of objects

;; A table whose keys are any objects, compared with eq?. The hash value of an
;; object is its address: %fxand does not check its operands, and clears the
;; tag of a pointer, which leaves a fixnum (docs/VALUES.md, rule 2). Since the
;; garbage collector moves objects, a table is rebuilt when there has been a
;; collection since it was filled.
(define-record identity-table
  keys values                           ; open addressing; free slots have the key #f
  count
  collections)                          ; (%gc-count) when the keys were placed

(define (make-identities) (make-identity-table (make-vector 16 #f) (make-vector 16 #f) 0 (%gc-count)))

(define (%address x) (%fxand x -1))

;; The slot of x, or the free one where it would go.
(define (%find-slot keys x)
  (let ((mask (- (vector-length keys) 1)))
    (let loop ((i (bitwise-and (%mix (%address x)) mask)))
      (let ((k (vector-ref keys i)))
        (if (or (eq? k x) (eq? k #f)) i (loop (bitwise-and (+ i 1) mask)))))))

(define (%identity-slot t x)
  (if (not (eq? (identity-table-collections t) (%gc-count)))
      (%place-again! t (vector-length (identity-table-keys t))))
  (let ((slot (%find-slot (identity-table-keys t) x)))
    ;; In case x or the keys moved while we were searching.
    (if (eq? (identity-table-collections t) (%gc-count)) slot (%identity-slot t x))))

(define (%place-again! t size)
  (let ((old-keys (identity-table-keys t)) (old-values (identity-table-values t))
        (keys (make-vector size #f)) (values (make-vector size #f)))
    (set-identity-table-collections! t (%gc-count))
    (do ((i 0 (+ i 1))) ((= i (vector-length old-keys)))
      (let ((k (vector-ref old-keys i)))
        (when k
          (let ((slot (%find-slot keys k)))
            (vector-set! keys slot k)
            (vector-set! values slot (vector-ref old-values i))))))
    (set-identity-table-keys! t keys)
    (set-identity-table-values! t values)))

(define (identity-ref t x default)
  (let ((slot (%identity-slot t x)))
    (if (vector-ref (identity-table-keys t) slot) (vector-ref (identity-table-values t) slot) default)))

(define (identity-set! t x value)
  (if (>= (* 2 (identity-table-count t)) (vector-length (identity-table-keys t)))
      (%place-again! t (* 2 (vector-length (identity-table-keys t)))))
  (let ((slot (%identity-slot t x)))
    (if (not (vector-ref (identity-table-keys t) slot))
        (set-identity-table-count! t (+ (identity-table-count t) 1)))
    (vector-set! (identity-table-keys t) slot x)
    (vector-set! (identity-table-values t) slot value)))

;;; ---------------------------------------------------------------- Equivalence

;; Is x equal, in the sense of eqv? and equal?, only to what is eq? to it? That is so for symbols and for all that
;; is no object in memory: fixnums, characters, constants, flonums without a box (docs/VALUES.md).
(define-layout (any-object value 2) (header word) (words address))
(define-primitive (%only-eq? (x value)) value
  (let ((tag (bitwise-and (value->word x) 7)))
    (cond ((= tag 1) #f)
          ((= tag 2) (= (bitwise-and (any-object-header x) #x1F00) #x400))
          (else #t))))

;; Are a and b two strings, flonums in boxes or large integers with the same contents? They are the objects whose
;; fields are not values, with kinds from 16 on: if kind, size and all words are the same.
(define-primitive (%same-contents? (a value) (b value)) value
  (if (and (= (bitwise-and (value->word a) 7) 2) (= (bitwise-and (value->word b) 7) 2)
           (= (any-object-header a) (any-object-header b)) (not (= (bitwise-and (any-object-header a) #x1000) 0)))
      (let* ((header (any-object-header a)) (count (unsigned-shift-right header 16))
             (size (if (= (bitwise-and header #x1F00) #x1000) count (* count 8)))
             (p (any-object-words a)) (q (any-object-words b)))
        (let loop ((i 0))
          (cond ((>= i size) #t)
                ((= (load (+ p i)) (load (+ q i))) (loop (+ i 8)))
                (else #f))))
      #f))

(define (r7:eqv? a b)
  (cond ((eq? a b) #t)
        ((%only-eq? a) #f)
        ((%same-contents? a b) (not (string? a)))
        ((%complex? a) (%complex-arithmetic 'eqv? a b))
        (else (%same-number? a b))))

;; equal? must terminate on circular data. Nearly all data is small, so first
;; compare while counting steps. If that takes too long, there may be a cycle:
;; start again and remember the pairs of objects that we have assumed equal.
(define (r7:equal? a b)
  (let ((same (%same-texts a b %type:text))) (if (eq? same 0) (%equal? a b) same)))
(define (%equal? a b)
  (if (or (pair? a) (vector? a))
      (let ((left (%equal-steps a b 1000000)))
        (cond ((> left 0) #t)
              ((< left 0) #f)
              (else (%equal-graphs? a b (make-identities)))))
      (%equal-leaves? a b)))

(define (%equal-leaves? a b)
  (cond ((eq? a b) #t)
        ((%only-eq? a) #f)
        (else
         (let ((same (%same-texts a b %type:text)))
           (cond ((not (eq? same 0)) same)
                 ((text? a) (and (text? b) (eq? 0 (%text-order a b))))
                 ((%same-contents? a b) #t)
                 (else (r7:eqv? a b)))))))

;; -1 if a and b differ. Otherwise the number of steps left of the n we had: if it is 0, we do not know.
;; A step is a pair or a vector; the stack only grows with the depth of the cars.
(define-macro (%equal-parts x y n)      ; most parts need no call
  (let ((a (gensym "a")) (b (gensym "b")))
    `(let ((,a ,x) (,b ,y)) (cond ((eq? ,a ,b) ,n) ((%only-eq? ,a) -1) (else (%equal-steps ,a ,b ,n))))))
(define (%equal-steps a b n)
  (cond ((= n 0) 0)
        ((pair? a)
         (if (pair? b)
             (let ((n (%equal-parts (car a) (car b) (- n 1))))
               (if (> n 0) (%equal-parts (cdr a) (cdr b) n) n))
             -1))
        ((vector? a)
         (if (and (vector? b) (= (vector-length a) (vector-length b)))
             (let loop ((i 0) (n (- n 1)))
               (if (or (<= n 0) (= i (vector-length a)))
                   n
                   (loop (+ i 1) (%equal-parts (vector-ref a i) (vector-ref b i) n))))
             -1))
        ((%equal-leaves? a b) n)
        (else -1)))

;; Objects assumed equal are in the same class. A class is a tree, whose nodes
;; know their parent. Each comparison of two pairs or vectors merges two
;; classes, so there are fewer of them than there are objects.
(define (%equal-graphs? a b parents)
  (define (root x)
    (let ((parent (identity-ref parents x #f)))
      (if parent
          (let ((r (root parent))) (identity-set! parents x r) r)
          x)))
  (define (same-class? a b)             ; if not, now they are
    (let ((ra (root a)) (rb (root b)))
      (or (eq? ra rb) (begin (identity-set! parents ra rb) #f))))
  (let equal ((a a) (b b))
    (cond ((eq? a b) #t)
          ((pair? a)
           (and (pair? b)
                (or (same-class? a b) (and (equal (car a) (car b)) (equal (cdr a) (cdr b))))))
          ((vector? a)
           (and (vector? b)
                (= (vector-length a) (vector-length b))
                (or (same-class? a b)
                    (let loop ((i 0))
                      (or (= i (vector-length a))
                          (and (equal (vector-ref a i) (vector-ref b i)) (loop (+ i 1))))))))
          (else (%equal-leaves? a b)))))

;;; ---------------------------------------------------------------- Lists

(define (r7:make-list n . fill)
  (if (not (and (fixnum? n) (>= n 0))) (%trap 'make-list n #f))
  (let ((x (if (pair? fill) (car fill) (void))))
    (let loop ((n n) (l '())) (if (= n 0) l (loop (- n 1) (cons x l))))))

(define (r7:list-set! l k x) (set-car! (list-tail l k) x))

;; With a key such as a symbol or a fixnum, all of these are memq and assq.
(define (r7:memv x l)
  (if (%only-eq? x) (memq x l) (let loop ((l l)) (and (pair? l) (if (r7:eqv? x (car l)) l (loop (cdr l)))))))
(define (r7:assv x l)
  (if (%only-eq? x) (assq x l) (let loop ((l l)) (and (pair? l) (if (r7:eqv? x (caar l)) (car l) (loop (cdr l)))))))

;; member and assoc take an optional predicate.
(define (r7:member x l . same?)
  (cond ((pair? same?)
         (let ((same? (car same?))) (let loop ((l l)) (and (pair? l) (if (same? x (car l)) l (loop (cdr l)))))))
        ((%only-eq? x) (memq x l))
        (else (let loop ((l l)) (and (pair? l) (if (r7:equal? x (car l)) l (loop (cdr l))))))))
(define (r7:assoc x l . same?)
  (cond ((pair? same?)
         (let ((same? (car same?))) (let loop ((l l)) (and (pair? l) (if (same? x (caar l)) (car l) (loop (cdr l)))))))
        ((%only-eq? x) (assq x l))
        (else (let loop ((l l)) (and (pair? l) (if (r7:equal? x (caar l)) (car l) (loop (cdr l))))))))

(define r7:apply
  (case-lambda
    ((f l) (apply f l))
    ((f a l) (apply f (cons a l)))
    ((f a . l) (apply f (let loop ((a a) (l l)) (if (null? l) a (cons a (loop (car l) (cdr l)))))))))

;; Compositions of three and four car and cdr that the core does not have.
(define (r7:caaaar x) (car (caaar x)))
(define (r7:caaadr x) (car (caadr x)))
(define (r7:caadar x) (car (cadar x)))
(define (r7:caaddr x) (car (caddr x)))
(define (r7:cadaar x) (car (cdaar x)))
(define (r7:cadadr x) (car (cdadr x)))
(define (r7:caddar x) (car (cddar x)))
(define (r7:cdaaar x) (cdr (caaar x)))
(define (r7:cdaadr x) (cdr (caadr x)))
(define (r7:cdadar x) (cdr (cadar x)))
(define (r7:cdaddr x) (cdr (caddr x)))
(define (r7:cddaar x) (cdr (cdaar x)))
(define (r7:cddadr x) (cdr (cdadr x)))
(define (r7:cdddar x) (cdr (cddar x)))

;;; ---------------------------------------------------------------- Vectors

(define (r7:make-vector n . fill) (make-vector n (if (pair? fill) (car fill) (void))))
(define (r7:vector->list v . range)
  (%with-range 'vector->list range (vector-length v)
    (lambda (start end)
      (let loop ((i (- end 1)) (l '())) (if (< i start) l (loop (- i 1) (cons (vector-ref v i) l)))))))
(define (r7:vector-copy v . range)
  (%with-range 'vector-copy range (vector-length v) (lambda (start end) (subvector v start end))))
(define (r7:vector-copy! to at from . range)
  (%with-range 'vector-copy! range (vector-length from)
    (lambda (start end)
      (if (not (and (fixnum? at) (<= 0 at (- (vector-length to) (- end start))))) (%trap 'vector-copy! at start))
      (vector-copy! to at from start (- end start)))))
(define (r7:vector-fill! v x . range)
  (%with-range 'vector-fill! range (vector-length v)
    (lambda (start end) (do ((i start (+ i 1))) ((= i end)) (vector-set! v i x)))))
(define r7:vector-append
  (case-lambda ((a b) (vector-append a b)) (l (list->vector (append-map vector->list l)))))
;; What f has returned is put into a new vector at the end: f may return again.
(define r7:vector-map
  (case-lambda
    ((f v)
     (let ((n (vector-length v)))
       (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (cons (f (vector-ref v i)) l)) (%reversed->vector l n)))))
    ((f v w)
     (let ((n (min (vector-length v) (vector-length w))))
       (let loop ((i 0) (l '()))
         (if (< i n) (loop (+ i 1) (cons (f (vector-ref v i) (vector-ref w i)) l)) (%reversed->vector l n)))))
    ((f v . more) (list->vector (apply map f (map vector->list (cons v more)))))))
(define (%reversed->vector l n)
  (let ((v (make-vector n 0)))
    (do ((i (- n 1) (- i 1)) (l l (cdr l))) ((< i 0) v) (vector-set! v i (car l)))))
(define r7:vector-for-each
  (case-lambda
    ((f v) (vector-for-each f v))
    ((f v w)
     (let ((n (min (vector-length v) (vector-length w))))
       (do ((i 0 (+ i 1))) ((= i n)) (f (vector-ref v i) (vector-ref w i)))))
    ((f v . more) (apply for-each f (map vector->list (cons v more))))))

;;; ---------------------------------------------------------------- Bytevectors: core strings

(define (r7:bytevector? x) (string? x))
(define (r7:make-bytevector n . fill) (make-string n (if (pair? fill) (car fill) 0)))
(define (r7:bytevector . l)
  (let ((b (make-string (length l) 0)))
    (let loop ((i 0) (l l)) (if (null? l) b (begin (byte-set! b i (car l)) (loop (+ i 1) (cdr l)))))))
(define (r7:bytevector-length b) (string-length b))
(define (r7:bytevector-u8-ref b i) (byte-ref b i))
(define (r7:bytevector-u8-set! b i x) (byte-set! b i x))
(define (r7:bytevector-append . l) (string-append* l))
(define (r7:bytevector-copy b . range)
  (%with-range 'bytevector-copy range (string-length b) (lambda (start end) (substring b start end))))
(define (r7:bytevector-copy! to at from . range)
  (%with-range 'bytevector-copy! range (string-length from)
    (lambda (start end) (string-copy! to at from start (- end start)))))
