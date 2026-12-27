;;; SRFI 160 (John Cowan and Shiro Kawai), the library for vectors of flonums. An element is a raw double, not a value: see
;;; docs/FLONUMS.md. As in 133.sld, one vector is a plain loop, more take a general way.
;;; Missing: f64vector-comparator, which needs SRFI 128, and the notation #f64(...) in programs and for `read'. `write' uses it.
;;; To store anything but a flonum is an error, also an exact number.

(define-library (srfi 160 f64)
  (export
    make-f64vector f64vector f64vector-unfold f64vector-unfold-right f64vector-copy f64vector-reverse-copy
    f64vector-append f64vector-concatenate f64vector-append-subvectors
    f64? f64vector? f64vector-empty? f64vector= f64vector-ref f64vector-length
    f64vector-take f64vector-take-right f64vector-drop f64vector-drop-right f64vector-segment
    f64vector-fold f64vector-fold-right f64vector-map f64vector-map! f64vector-for-each f64vector-count f64vector-cumulate
    f64vector-take-while f64vector-take-while-right f64vector-drop-while f64vector-drop-while-right
    f64vector-index f64vector-index-right f64vector-skip f64vector-skip-right f64vector-any f64vector-every
    f64vector-partition f64vector-filter f64vector-remove
    f64vector-set! f64vector-swap! f64vector-fill! f64vector-reverse! f64vector-copy! f64vector-reverse-copy!
    f64vector-unfold! f64vector-unfold-right!
    f64vector->list reverse-f64vector->list list->f64vector reverse-list->f64vector f64vector->vector vector->f64vector
    make-f64vector-generator write-f64vector)
  (import (scheme base) (scheme case-lambda) (scheme cxr) (scheme write) (srfi ranges)
          (rename (only (tower core) f64vector? f64vector-ref f64vector-set! f64vector-length make-f64vector flonum? fixnum? %trap)
                  (make-f64vector make-filled) (flonum? f64?)))
  (begin

    ;; ---- Several vectors: the length of the shortest; their elements in place i

    (define (shortest v vs) (apply min (f64vector-length v) (map f64vector-length vs)))
    (define (refs vs i) (map (lambda (v) (f64vector-ref v i)) vs))

    ;; ---- Constructors

    (define make-f64vector (case-lambda ((n) (make-filled n 0.0)) ((n x) (make-filled n x))))
    (define (f64vector . l) (list->f64vector l))
    (define (f64vector-unfold f n seed)
      (let ((v (make-filled n 0.0))) (f64vector-unfold! f v 0 n seed) v))
    (define (f64vector-unfold-right f n seed)
      (let ((v (make-filled n 0.0))) (f64vector-unfold-right! f v 0 n seed) v))
    (define (f64vector-copy v . range)
      (with-range 'f64vector-copy range (f64vector-length v)
        (lambda (start end) (let ((new (make-filled (- end start) 0.0))) (copy! new 0 v start end) new))))
    (define (f64vector-reverse-copy v . range)
      (with-range 'f64vector-reverse-copy range (f64vector-length v)
        (lambda (start end) (let ((new (make-filled (- end start) 0.0))) (reverse-copy! new 0 v start end) new))))
    (define (f64vector-append . vs) (f64vector-concatenate vs))
    (define (f64vector-concatenate vs)
      (let ((new (make-filled (apply + (map f64vector-length vs)) 0.0)))
        (let loop ((vs vs) (at 0))
          (if (null? vs) new
              (let ((n (f64vector-length (car vs))))
                (copy! new at (car vs) 0 n)
                (loop (cdr vs) (+ at n)))))))
    (define (f64vector-append-subvectors . l)
      (f64vector-concatenate
        (let loop ((l l)) (if (null? l) '() (cons (f64vector-copy (car l) (cadr l) (caddr l)) (loop (cdddr l)))))))

    ;; ---- Predicates

    (define (f64vector-empty? v) (= (f64vector-length v) 0))
    (define (same? a b)
      (let ((n (f64vector-length a)))
        (and (= n (f64vector-length b))
             (let loop ((i 0)) (or (= i n) (and (= (f64vector-ref a i) (f64vector-ref b i)) (loop (+ i 1))))))))
    (define (f64vector= . vs)
      (or (null? vs)
          (let loop ((v (car vs)) (vs (cdr vs))) (or (null? vs) (and (same? v (car vs)) (loop (car vs) (cdr vs)))))))

    ;; ---- Parts

    (define (f64vector-take v n) (f64vector-copy v 0 n))
    (define (f64vector-take-right v n) (let ((end (f64vector-length v))) (f64vector-copy v (- end n) end)))
    (define (f64vector-drop v n) (f64vector-copy v n))
    (define (f64vector-drop-right v n) (f64vector-copy v 0 (- (f64vector-length v) n)))
    (define (f64vector-segment v n)
      (if (not (and (fixnum? n) (> n 0))) (%trap 'f64vector-segment n v))
      (let ((end (f64vector-length v)))
        (let loop ((i 0)) (if (>= i end) '() (cons (f64vector-copy v i (min end (+ i n))) (loop (+ i n)))))))

    ;; ---- Iteration

    (define (f64vector-fold f acc v . vs)
      (if (null? vs)
          (let ((n (f64vector-length v)))
            (let loop ((i 0) (acc acc)) (if (= i n) acc (loop (+ i 1) (f acc (f64vector-ref v i))))))
          (let ((n (shortest v vs)))
            (let loop ((i 0) (acc acc)) (if (= i n) acc (loop (+ i 1) (apply f acc (refs (cons v vs) i))))))))
    (define (f64vector-fold-right f acc v . vs)
      (let loop ((i (- (shortest v vs) 1)) (acc acc))
        (if (< i 0) acc (loop (- i 1) (if (null? vs) (f acc (f64vector-ref v i)) (apply f acc (refs (cons v vs) i)))))))
    (define (map-into! new n f v vs)
      (do ((i 0 (+ i 1))) ((= i n) new)
        (f64vector-set! new i (if (null? vs) (f (f64vector-ref v i)) (apply f (refs (cons v vs) i))))))
    (define (f64vector-map f v . vs) (let ((n (shortest v vs))) (map-into! (make-filled n 0.0) n f v vs)))
    (define (f64vector-map! f v . vs) (map-into! v (shortest v vs) f v vs))
    (define (f64vector-for-each f v . vs)
      (let ((n (shortest v vs)))
        (do ((i 0 (+ i 1))) ((= i n)) (if (null? vs) (f (f64vector-ref v i)) (apply f (refs (cons v vs) i))))))
    (define (f64vector-count ok? v . vs)
      (let ((n (shortest v vs)))
        (let loop ((i 0) (count 0))
          (if (= i n) count
              (loop (+ i 1) (if (if (null? vs) (ok? (f64vector-ref v i)) (apply ok? (refs (cons v vs) i))) (+ count 1) count))))))
    (define (f64vector-cumulate f seed v)
      (let* ((n (f64vector-length v)) (new (make-filled n 0.0)))
        (let loop ((i 0) (acc seed))
          (if (= i n) new
              (let ((acc (f acc (f64vector-ref v i)))) (f64vector-set! new i acc) (loop (+ i 1) acc))))))

    ;; ---- Searching

    (define (f64vector-index ok? v . vs)
      (let ((n (shortest v vs)))
        (let loop ((i 0))
          (cond ((= i n) #f)
                ((if (null? vs) (ok? (f64vector-ref v i)) (apply ok? (refs (cons v vs) i))) i)
                (else (loop (+ i 1)))))))
    (define (f64vector-index-right ok? v . vs)
      (let loop ((i (- (shortest v vs) 1)))
        (cond ((< i 0) #f)
              ((if (null? vs) (ok? (f64vector-ref v i)) (apply ok? (refs (cons v vs) i))) i)
              (else (loop (- i 1))))))
    (define (f64vector-skip ok? . vs) (apply f64vector-index (lambda l (not (apply ok? l))) vs))
    (define (f64vector-skip-right ok? . vs) (apply f64vector-index-right (lambda l (not (apply ok? l))) vs))
    (define (f64vector-any ok? v . vs)
      (let ((n (shortest v vs)))
        (let loop ((i 0)) (and (< i n) (or (apply ok? (f64vector-ref v i) (refs vs i)) (loop (+ i 1)))))))
    (define (f64vector-every ok? v . vs)
      (let ((n (shortest v vs)))
        (let loop ((i 0) (last #t))
          (if (= i n) last (let ((x (apply ok? (f64vector-ref v i) (refs vs i)))) (and x (loop (+ i 1) x)))))))
    (define (f64vector-take-while ok? v) (f64vector-copy v 0 (or (f64vector-skip ok? v) (f64vector-length v))))
    (define (f64vector-drop-while ok? v) (f64vector-copy v (or (f64vector-skip ok? v) (f64vector-length v))))
    (define (behind i) (if i (+ i 1) 0))
    (define (f64vector-take-while-right ok? v) (f64vector-copy v (behind (f64vector-skip-right ok? v))))
    (define (f64vector-drop-while-right ok? v) (f64vector-copy v 0 (behind (f64vector-skip-right ok? v))))
    (define (f64vector-partition ok? v)
      (let* ((n (f64vector-length v)) (new (make-filled n 0.0)))
        (let loop ((i 0) (good 0) (others '()))
          (cond ((< i n)
                 (let ((x (f64vector-ref v i)))
                   (cond ((ok? x) (f64vector-set! new good x) (loop (+ i 1) (+ good 1) others))
                         (else (loop (+ i 1) good (cons x others))))))
                (else
                 (let put ((i (- n 1)) (l others)) (when (pair? l) (f64vector-set! new i (car l)) (put (- i 1) (cdr l))))
                 (values new good))))))
    (define (f64vector-filter ok? v) (list->f64vector (f64vector-fold-right (lambda (l x) (if (ok? x) (cons x l) l)) '() v)))
    (define (f64vector-remove ok? v) (f64vector-filter (lambda (x) (not (ok? x))) v))

    ;; ---- Changes

    (define (f64vector-swap! v i j)
      (let ((x (f64vector-ref v i))) (f64vector-set! v i (f64vector-ref v j)) (f64vector-set! v j x)))
    (define (f64vector-fill! v x . range)
      (with-range 'f64vector-fill! range (f64vector-length v)
        (lambda (start end) (do ((i start (+ i 1))) ((= i end)) (f64vector-set! v i x)))))
    (define (f64vector-reverse! v . range)
      (with-range 'f64vector-reverse! range (f64vector-length v)
        (lambda (start end)
          (let loop ((i start) (j (- end 1))) (when (< i j) (f64vector-swap! v i j) (loop (+ i 1) (- j 1)))))))
    ;; The ranges have been checked; `to' has room, or it is an error before anything has changed. It may be the same vector.
    (define (check-room who to at n)
      (if (not (and (fixnum? at) (<= 0 at) (<= (+ at n) (f64vector-length to)))) (%trap who to at)))
    (define (copy! to at from start end)
      (if (< at start)
          (do ((i start (+ i 1)) (j at (+ j 1))) ((= i end)) (f64vector-set! to j (f64vector-ref from i)))
          (do ((i (- end 1) (- i 1)) (j (+ at (- end start 1)) (- j 1))) ((< i start)) (f64vector-set! to j (f64vector-ref from i)))))
    (define (reverse-copy! to at from start end)
      (do ((i (- end 1) (- i 1)) (j at (+ j 1))) ((< i start)) (f64vector-set! to j (f64vector-ref from i))))
    (define (f64vector-copy! to at from . range)
      (with-range 'f64vector-copy! range (f64vector-length from)
        (lambda (start end) (check-room 'f64vector-copy! to at (- end start)) (copy! to at from start end))))
    (define (f64vector-reverse-copy! to at from . range)
      (with-range 'f64vector-reverse-copy! range (f64vector-length from)
        (lambda (start end)
          (check-room 'f64vector-reverse-copy! to at (- end start))
          (if (eq? to from) (reverse-copy! to at (f64vector-copy from start end) 0 (- end start)) (reverse-copy! to at from start end)))))
    ;; f gets the index in the vector and the state, and returns the element and the next state.
    (define (f64vector-unfold! f v start end seed)
      (let loop ((i start) (state seed))
        (when (< i end)
          (let-values (((x state) (f i state))) (f64vector-set! v i x) (loop (+ i 1) state)))))
    (define (f64vector-unfold-right! f v start end seed)
      (let loop ((i (- end 1)) (state seed))
        (when (>= i start)
          (let-values (((x state) (f i state))) (f64vector-set! v i x) (loop (- i 1) state)))))

    ;; ---- Conversion

    (define (f64vector->list v . range)
      (with-range 'f64vector->list range (f64vector-length v)
        (lambda (start end) (let loop ((i (- end 1)) (l '())) (if (< i start) l (loop (- i 1) (cons (f64vector-ref v i) l)))))))
    (define (reverse-f64vector->list v . range)
      (with-range 'reverse-f64vector->list range (f64vector-length v)
        (lambda (start end) (let loop ((i start) (l '())) (if (= i end) l (loop (+ i 1) (cons (f64vector-ref v i) l)))))))
    (define (list->f64vector l)
      (let ((v (make-filled (length l) 0.0)))
        (do ((i 0 (+ i 1)) (l l (cdr l))) ((null? l) v) (f64vector-set! v i (car l)))))
    (define (reverse-list->f64vector l)
      (let* ((n (length l)) (v (make-filled n 0.0)))
        (do ((i (- n 1) (- i 1)) (l l (cdr l))) ((null? l) v) (f64vector-set! v i (car l)))))
    (define (f64vector->vector v . range) (list->vector (apply f64vector->list v range)))
    (define (vector->f64vector v . range)
      (with-range 'vector->f64vector range (vector-length v)
        (lambda (start end)
          (let ((new (make-filled (- end start) 0.0)))
            (do ((i start (+ i 1))) ((= i end) new) (f64vector-set! new (- i start) (vector-ref v i)))))))

    ;; ---- Others

    (define (make-f64vector-generator v)
      (let ((i 0) (n (f64vector-length v)))
        (lambda () (if (= i n) (eof-object) (let ((x (f64vector-ref v i))) (set! i (+ i 1)) x)))))
    (define write-f64vector (case-lambda ((v) (write v)) ((v port) (write v port))))))
