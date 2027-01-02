;;; hash.scm -- hash tables that remember insertion order.
;;;
;;; The layout is that of Python's dictionaries. The keys and values are in
;;; `entries', [key0 value0 key1 value1 ...], in insertion order. `index' is an
;;; open addressing hash table, of positions in `entries'. Iteration is a scan
;;; of a dense vector, and its order is a function of the operations performed,
;;; never of addresses: compiler output is reproducible.
;;;
;;; Keys are symbols, fixnums, characters, flonums, strings, booleans, (), and
;;; lists of those. Strings and lists are compared by content and must not be
;;; mutated while in a table. Other objects have no identity that survives a
;;; garbage collection which could be hashed, so they are an error.
;;;
;;; No other thread of the same processor gets into a look-up or a change (declare (not interrupts-enabled)), unless it has to call
;;; `equal?', for keys that are strings or lists and not eq?. Threads of several processors need a mutex.

(define-record hash-table
  entries    ; vector; its length, a power of 2, is also that of index
  index      ; vector: position of a key in entries, or -1
  used       ; first free position in entries
  count)     ; number of live entries: deleted ones have key (void)

(define (make-table) (make-hash-table (make-vector 8 #f) (make-vector 8 -1) 0 0))
(define (table? x) (hash-table? x))
(define (table-count t) (hash-table-count t))

;;; ---------------------------------------------------------------- Hashing

(define (%hash k)
  (declare (not interrupts-enabled))
  (cond ((symbol? k) (symbol-hash k))
        ((fixnum? k) (%mix k))
        ((string? k) (string-hash k))
        ((pair? k) (%mix (wrap+ (wrap* (%hash (car k)) 31) (%hash (cdr k)))))
        ((char? k) (%mix (char->integer k)))
        ((flonum? k) (%mix (wrap+ (wrap* (flonum-high k) 31) (flonum-low k))))
        ((null? k) 1)
        ((eq? k #t) 2)
        ((eq? k #f) 3)
        ((%special? k) (%mix (%special-number k)))
        (else (%hash-other k))))
(define (%hash-other k) (%trap 'hash k #f)) ; for exact numbers: see lib/exact.scm

;; Fibonacci hashing: multiply by 2^61 / golden ratio^2, and keep the high bits,
;; which depend on all bits of n.
(define (%mix n) (shift-right (wrap* n 880753656798294137) 30))

;; Are keys equal to k those that are eq? to it?
(define (%word? k) (if (symbol? k) #t (if (fixnum? k) #t (char? k))))

;;; ---------------------------------------------------------------- Lookup

;; The position of key k, of hash h, in the entries, or -1. Probing is linear;
;; it ends, as at least half of the index is empty.
(define (%table-find t k h)
  (declare (not interrupts-enabled))
  (let ((entries (hash-table-entries t)) (index (hash-table-index t)))
    (let ((mask (- (vector-length index) 1)))
      (if (%word? k)
          (let loop ((i (bitwise-and h mask)))
            (let ((at (vector-ref index i)))
              (cond ((< at 0) at)
                    ((eq? k (vector-ref entries at)) at)
                    (else (loop (bitwise-and (+ i 1) mask))))))
          (let loop ((i (bitwise-and h mask)))
            (let ((at (vector-ref index i)))
              (cond ((< at 0) at)
                    ((equal? k (vector-ref entries at)) at)
                    (else (loop (bitwise-and (+ i 1) mask))))))))))

(define (table-ref t k default)
  (declare (not interrupts-enabled))
  (let ((at (%table-find t k (%hash k))))
    (if (< at 0) default (vector-ref (hash-table-entries t) (+ at 1)))))

(define (table-has? t k)
  (declare (not interrupts-enabled))
  (>= (%table-find t k (%hash k)) 0))

;;; ---------------------------------------------------------------- Update

(define (table-set! t k v)
  (declare (not interrupts-enabled))
  (let ((h (%hash k)))
    (let ((at (%table-find t k h)))
      (if (>= at 0)
          (vector-set! (hash-table-entries t) (+ at 1) v)
          (begin
            (if (= (hash-table-used t) (vector-length (hash-table-entries t))) (%table-rebuild! t))
            (%table-add! t k v h))))))

;; Replace the value v of k (or default, if absent) by (f v).
(define (table-update! t k f default)
  (table-set! t k (f (table-ref t k default))))

;; Add a key known to be absent, when there is room.
(define (%table-add! t k v h)
  (declare (not interrupts-enabled))
  (let ((at (hash-table-used t)) (index (hash-table-index t)) (entries (hash-table-entries t)))
    (let ((mask (- (vector-length index) 1)))
      (let loop ((i (bitwise-and h mask)))
        (if (< (vector-ref index i) 0)
            (vector-set! index i at)
            (loop (bitwise-and (+ i 1) mask)))))
    (vector-set! entries at k)
    (vector-set! entries (+ at 1) v)
    (set-hash-table-used! t (+ at 2))
    (set-hash-table-count! t (+ (hash-table-count t) 1))))

;; The entry becomes a hole, still reachable from the index so that probing
;; goes past it.
(define (table-delete! t k)
  (declare (not interrupts-enabled))
  (let ((at (%table-find t k (%hash k))) (entries (hash-table-entries t)))
    (when (>= at 0)
      (vector-set! entries at (void))
      (vector-set! entries (+ at 1) #f)
      (set-hash-table-count! t (- (hash-table-count t) 1)))))

;; Entries are full: squeeze out the holes, and double the size unless that has
;; freed half of it.
(define (%table-rebuild! t)
  (declare (not interrupts-enabled))
  (let ((old (hash-table-entries t)) (size (vector-length (hash-table-entries t))))
    (let ((size (if (> (* 4 (hash-table-count t)) size) (* 2 size) size)))
      (set-hash-table-entries! t (make-vector size #f))
      (set-hash-table-index! t (make-vector size -1))
      (set-hash-table-used! t 0)
      (set-hash-table-count! t 0)
      (%entries-for-each (lambda (k v) (%table-add! t k v (%hash k))) old (vector-length old)))))

(define (table-clear! t)
  (declare (not interrupts-enabled))
  (let ((new (make-table)))
    (set-hash-table-entries! t (hash-table-entries new))
    (set-hash-table-index! t (hash-table-index new))
    (set-hash-table-used! t 0)
    (set-hash-table-count! t 0)))

;;; ---------------------------------------------------------------- Iteration, in insertion order

(define (%entries-for-each f entries used)
  (declare (not interrupts-enabled))
  (let loop ((at 0))
    (when (< at used)
      (let ((k (vector-ref entries at)))
        (unless (void? k) (f k (vector-ref entries (+ at 1)))))
      (loop (+ at 2)))))

;; Call (f key value) for each entry. f may delete entries, and change the value
;; of existing keys. Whether it sees those that it adds is not specified.
(define (table-for-each f t)
  (%entries-for-each f (hash-table-entries t) (hash-table-used t)))

;; (f acc key value), over all entries, last to first: handy to build lists.
(define (%table-fold-back f acc t)
  (let ((entries (hash-table-entries t)))
    (let loop ((at (- (hash-table-used t) 2)) (acc acc))
      (cond ((< at 0) acc)
            ((void? (vector-ref entries at)) (loop (- at 2) acc))
            (else (loop (- at 2) (f acc (vector-ref entries at) (vector-ref entries (+ at 1)))))))))

(define (table-keys t) (%table-fold-back (lambda (l k v) (cons k l)) '() t))
(define (table-values t) (%table-fold-back (lambda (l k v) (cons v l)) '() t))
(define (table->list t) (%table-fold-back (lambda (l k v) (cons (cons k v) l)) '() t))

(define (list->table alist)
  (let ((t (make-table)))
    (for-each (lambda (p) (table-set! t (car p) (cdr p))) alist)
    t))

(define (table-copy t)
  (make-hash-table (vector-copy (hash-table-entries t)) (vector-copy (hash-table-index t))
                   (hash-table-used t) (hash-table-count t)))
