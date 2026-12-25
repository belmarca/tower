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
                 ((text? a) (and (text? b) (eq? 0 (%text-chars-order (text-chars a) (text-chars b)))))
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
  (let ((x (if (pair? fill) (car fill) (void))))
    (let loop ((n (%length n 'make-list)) (l '())) (if (= n 0) l (loop (- n 1) (cons x l))))))

;; The part of l after k elements.
(define (%tail l k who)
  (let loop ((rest l) (n (if (fixnum? k) k (%wrong who "not an index" k))))
    (cond ((eq? n 0) rest)
          ((pair? rest) (loop (cdr rest) (- n 1)))
          (else (%trap who l k)))))
(define (r7:list-tail l k) (%tail l k 'list-tail))
(define (r7:list-ref l k)
  (let ((rest (%tail l k 'list-ref))) (if (pair? rest) (car rest) (%trap 'list-ref l k))))
(define (r7:list-set! l k x)
  (let ((rest (%tail l k 'list-set!))) (if (pair? rest) (set-car! rest x) (%trap 'list-set! l k))))

;; With a key such as a symbol or a fixnum, all of these are memq and assq.
(define (r7:memv x l)
  (if (%only-eq? x) (memq x l) (let loop ((l l)) (and (pair? l) (if (r7:eqv? x (car l)) l (loop (cdr l)))))))
;; The key of an element of an association list, a variable.
(define-macro (%key e who) `(if (pair? ,e) (car ,e) (%wrong ,who "not a pair" ,e)))
(define-macro (%find-key l same? who) `(let loop ((l ,l)) (and (pair? l) (let ((e (car l))) (if (,same? x (%key e ,who)) e (loop (cdr l)))))))
(define (r7:assq x l) (if (pair? l) (let ((e (car l))) (if (eq? x (%key e 'assq)) e (r7:assq x (cdr l)))) #f))
(define (r7:assv x l) (if (%only-eq? x) (%find-key l eq? 'assv) (%find-key l r7:eqv? 'assv)))

;; member and assoc take an optional predicate.
(define (r7:member x l . same?)
  (cond ((pair? same?)
         (let ((same? (car same?))) (let loop ((l l)) (and (pair? l) (if (same? x (car l)) l (loop (cdr l)))))))
        ((%only-eq? x) (memq x l))
        (else (let loop ((l l)) (and (pair? l) (if (r7:equal? x (car l)) l (loop (cdr l))))))))
(define (r7:assoc x l . same?)
  (cond ((pair? same?)
         (let ((same? (car same?))) (%find-key l same? 'assoc)))
        ((%only-eq? x) (%find-key l eq? 'assoc))
        (else (%find-key l r7:equal? 'assoc))))

(define r7:apply
  (case-lambda
    ((f l) (apply f l))
    ((f a l) (apply f (cons a l)))
    ((f a . l) (apply f (let loop ((a a) (l l)) (if (null? l) a (cons a (loop (car l) (cdr l)))))))))

;; The compositions of car and cdr: (%define-compositions (cadr d a) ...), where d and a are the steps.
(define-macro (%define-compositions . names)
  (cons 'begin
        (map (lambda (l)
               (let ((name (car l)))
                 (define (then steps x)
                   (if (null? steps) x
                       (let ((y (gensym "part")))
                         `(let ((,y (if (pair? ,x) (,(if (eq? (car steps) 'a) 'car 'cdr) ,x) (%wrong ',name "there is no such part in" x))))
                            ,(then (cdr steps) y)))))
                 `(define (,(symbol-append "r7:" name) x) ,(then (cdr l) 'x))))
             names)))
(%define-compositions
  (caar a a) (cadr d a) (cdar a d) (cddr d d)
  (caaar a a a) (caadr d a a) (cadar a d a) (caddr d d a) (cdaar a a d) (cdadr d a d) (cddar a d d) (cdddr d d d)
  (caaaar a a a a) (caaadr d a a a) (caadar a d a a) (caaddr d d a a) (cadaar a a d a) (cadadr d a d a)
  (caddar a d d a) (cadddr d d d a) (cdaaar a a a d) (cdaadr d a a d) (cdadar a d a d) (cdaddr d d a d)
  (cddaar a a d d) (cddadr d a d d) (cdddar a d d d) (cddddr d d d d))

;;; ---------------------------------------------------------------- Vectors

(define (r7:make-vector n . fill) (make-vector (%length n 'make-vector) (if (pair? fill) (car fill) (void))))
(define (r7:vector->list v . range)
  (%with-range 'vector->list range (vector-length (%vector v 'vector->list))
    (lambda (start end)
      (let loop ((i (- end 1)) (l '())) (if (< i start) l (loop (- i 1) (cons (vector-ref v i) l)))))))
(define (r7:vector-copy v . range)
  (%with-range 'vector-copy range (vector-length (%vector v 'vector-copy)) (lambda (start end) (subvector v start end))))
(define (r7:vector-copy! to at from . range)
  (%with-range 'vector-copy! range (vector-length (%vector from 'vector-copy!))
    (lambda (start end)
      (if (not (and (fixnum? at) (<= 0 at (- (vector-length (%vector to 'vector-copy!)) (- end start)))))
          (%wrong 'vector-copy! "so many elements do not fit at" at))
      (vector-copy! to at from start (- end start)))))
(define (r7:vector-fill! v x . range)
  (%with-range 'vector-fill! range (vector-length (%vector v 'vector-fill!))
    (lambda (start end) (do ((i start (+ i 1))) ((= i end)) (vector-set! v i x)))))
(define r7:vector-append
  (case-lambda
    ((a b) (vector-append (%vector a 'vector-append) (%vector b 'vector-append)))
    (l (list->vector (append-map (lambda (v) (vector->list (%vector v 'vector-append))) l)))))
;; What f has returned is put into a new vector at the end: f may return again.
(define r7:vector-map
  (case-lambda
    ((f v)
     (let ((n (vector-length (%vector v 'vector-map))))
       (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (cons (f (vector-ref v i)) l)) (%reversed->vector l n)))))
    ((f v w)
     (let ((n (min (vector-length (%vector v 'vector-map)) (vector-length (%vector w 'vector-map)))))
       (let loop ((i 0) (l '()))
         (if (< i n) (loop (+ i 1) (cons (f (vector-ref v i) (vector-ref w i)) l)) (%reversed->vector l n)))))
    ((f v . more) (list->vector (apply map f (map (lambda (v) (vector->list (%vector v 'vector-map))) (cons v more)))))))
(define (%reversed->vector l n)
  (let ((v (make-vector n 0)))
    (do ((i (- n 1) (- i 1)) (l l (cdr l))) ((< i 0) v) (vector-set! v i (car l)))))
(define r7:vector-for-each
  (case-lambda
    ((f v) (vector-for-each f (%vector v 'vector-for-each)))
    ((f v w)
     (let ((n (min (vector-length (%vector v 'vector-for-each)) (vector-length (%vector w 'vector-for-each)))))
       (do ((i 0 (+ i 1))) ((= i n)) (f (vector-ref v i) (vector-ref w i)))))
    ((f v . more) (apply for-each f (map (lambda (v) (vector->list (%vector v 'vector-for-each))) (cons v more))))))

;;; ---------------------------------------------------------------- Bytevectors: core strings

(define (r7:bytevector? x) (string? x))
(define (r7:make-bytevector n . fill)
  (let ((x (if (pair? fill) (car fill) 0))) (make-string (%length n 'make-bytevector) (%byte x 'make-bytevector))))
(define (r7:bytevector . l)
  (let ((b (make-string (length l) 0)))
    (let loop ((i 0) (l l)) (if (null? l) b (let ((x (car l))) (byte-set! b i (%byte x 'bytevector)) (loop (+ i 1) (cdr l)))))))
(define (r7:bytevector-length b) (string-length (%bytes b 'bytevector-length)))
(define (r7:bytevector-u8-ref b i)
  (byte-ref b (%index i (string-length (%bytes b 'bytevector-u8-ref)) b 'bytevector-u8-ref)))
(define (r7:bytevector-u8-set! b i x)
  (byte-set! b (%index i (string-length (%bytes b 'bytevector-u8-set!)) b 'bytevector-u8-set!) (%byte x 'bytevector-u8-set!)))
(define (r7:bytevector-append . l)
  (for-each (lambda (b) (%bytes b 'bytevector-append)) l)
  (string-append* l))
(define (r7:bytevector-copy b . range)
  (%with-range 'bytevector-copy range (string-length (%bytes b 'bytevector-copy)) (lambda (start end) (substring b start end))))
(define (r7:bytevector-copy! to at from . range)
  (%with-range 'bytevector-copy! range (string-length (%bytes from 'bytevector-copy!))
    (lambda (start end)
      (if (not (and (fixnum? at) (<= 0 at (- (string-length (%bytes to 'bytevector-copy!)) (- end start)))))
          (%wrong 'bytevector-copy! "so many bytes do not fit at" at))
      (string-copy! to at from start (- end start)))))
