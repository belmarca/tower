;;; SRFI 133: vectors. As in 1.sld, one vector is a plain loop, more take a general way.
;;; The text does not say what index vector-unfold! gives to f: it is that in the vector, as in other implementations.

(define-library (srfi 133)
  (export
    make-vector vector vector-unfold vector-unfold-right vector-copy vector-reverse-copy
    vector-append vector-concatenate vector-append-subvectors
    vector? vector-empty? vector= vector-ref vector-length
    vector-fold vector-fold-right vector-map vector-map! vector-for-each vector-count vector-cumulate
    vector-index vector-index-right vector-skip vector-skip-right vector-binary-search vector-any vector-every vector-partition
    vector-set! vector-swap! vector-fill! vector-reverse! vector-copy! vector-reverse-copy! vector-unfold! vector-unfold-right!
    vector->list reverse-vector->list list->vector reverse-list->vector vector->string string->vector)
  (import (scheme base) (only (tower core) %with-range))
  (begin

    ;; ---- Several vectors: the length of the shortest, or of all; their elements in place i

    (define (shortest v vs) (apply min (vector-length v) (map vector-length vs)))
    (define (same-length who v vs)
      (if (not (or (null? vs) (apply = (vector-length v) (map vector-length vs))))
          (error (string-append who ": vectors of different lengths:") (cons v vs)))
      (vector-length v))
    (define (refs vs i) (map (lambda (v) (vector-ref v i)) vs))

    ;; ---- Constructors

    (define (vector-unfold f n . seeds)
      (let ((v (make-vector n))) (apply vector-unfold! f v 0 n seeds) v))
    (define (vector-unfold-right f n . seeds)
      (let ((v (make-vector n))) (apply vector-unfold-right! f v 0 n seeds) v))
    ;; Put into v what f gives for from, from + step ...; to is the first place that is not changed.
    (define (unfold! f v from to step seeds)
      (cond ((null? seeds)
             (let loop ((i from))
               (when (not (= i to)) (vector-set! v i (f i)) (loop (+ i step)))))
            ((null? (cdr seeds))
             (let loop ((i from) (seed (car seeds)))
               (when (not (= i to))
                 (call-with-values (lambda () (f i seed))
                   (lambda (x seed) (vector-set! v i x) (loop (+ i step) seed))))))
            (else
             (let loop ((i from) (seeds seeds))
               (when (not (= i to))
                 (call-with-values (lambda () (apply f i seeds))
                   (lambda (x . seeds) (vector-set! v i x) (loop (+ i step) seeds))))))))
    (define (vector-unfold! f v start end . seeds)
      (%with-range 'vector-unfold! (list start end) (vector-length v)
        (lambda (start end) (unfold! f v start end 1 seeds))))
    (define (vector-unfold-right! f v start end . seeds)
      (%with-range 'vector-unfold-right! (list start end) (vector-length v)
        (lambda (start end) (unfold! f v (- end 1) (- start 1) -1 seeds))))

    (define (vector-reverse-copy v . range)
      (%with-range 'vector-reverse-copy range (vector-length v)
        (lambda (start end) (let ((to (make-vector (- end start)))) (vector-reverse-copy! to 0 v start end) to))))
    (define (vector-concatenate vs) (apply vector-append vs))
    (define (vector-append-subvectors . l)
      (let* ((parts (let loop ((l l)) (if (null? l) '() (cons (vector-copy (car l) (cadr l) (caddr l)) (loop (cdddr l)))))))
        (vector-concatenate parts)))
    (define (caddr l) (car (cddr l)))
    (define (cdddr l) (cdr (cddr l)))

    ;; ---- Predicates

    (define (vector-empty? v) (= (vector-length v) 0))
    (define (vector= same? . vs)
      (define (equal2? a b)
        (let ((n (vector-length a)))
          (and (= n (vector-length b))
               (let loop ((i 0)) (or (= i n) (and (same? (vector-ref a i) (vector-ref b i)) (loop (+ i 1))))))))
      (or (null? vs)
          (let loop ((a (car vs)) (vs (cdr vs))) (or (null? vs) (and (equal2? a (car vs)) (loop (car vs) (cdr vs)))))))

    ;; ---- Iteration

    (define (vector-fold f acc v . more)
      (if (null? more)
          (let ((n (vector-length v)))
            (let loop ((i 0) (acc acc)) (if (= i n) acc (loop (+ i 1) (f acc (vector-ref v i))))))
          (let ((n (shortest v more)) (vs (cons v more)))
            (let loop ((i 0) (acc acc)) (if (= i n) acc (loop (+ i 1) (apply f acc (refs vs i))))))))
    (define (vector-fold-right f acc v . more)
      (if (null? more)
          (let loop ((i (- (vector-length v) 1)) (acc acc)) (if (< i 0) acc (loop (- i 1) (f acc (vector-ref v i)))))
          (let ((vs (cons v more)))
            (let loop ((i (- (shortest v more) 1)) (acc acc)) (if (< i 0) acc (loop (- i 1) (apply f acc (refs vs i))))))))
    (define (vector-map! f v . more)
      (if (null? more)
          (let ((n (vector-length v)))
            (let loop ((i 0)) (when (< i n) (vector-set! v i (f (vector-ref v i))) (loop (+ i 1)))))
          (let ((n (shortest v more)) (vs (cons v more)))
            (let loop ((i 0)) (when (< i n) (vector-set! v i (apply f (refs vs i))) (loop (+ i 1)))))))
    (define (vector-count ok? v . more)
      (if (null? more)
          (vector-fold (lambda (n x) (if (ok? x) (+ n 1) n)) 0 v)
          (apply vector-fold (lambda (n . l) (if (apply ok? l) (+ n 1) n)) 0 v more)))
    (define (vector-cumulate f acc v)
      (let* ((n (vector-length v)) (new (make-vector n)))
        (let loop ((i 0) (acc acc))
          (if (= i n) new (let ((acc (f acc (vector-ref v i)))) (vector-set! new i acc) (loop (+ i 1) acc))))))

    ;; ---- Search

    (define (vector-index ok? v . more)
      (if (null? more)
          (let ((n (vector-length v)))
            (let loop ((i 0)) (cond ((= i n) #f) ((ok? (vector-ref v i)) i) (else (loop (+ i 1))))))
          (let ((n (shortest v more)) (vs (cons v more)))
            (let loop ((i 0)) (cond ((= i n) #f) ((apply ok? (refs vs i)) i) (else (loop (+ i 1))))))))
    (define (vector-index-right ok? v . more)
      (if (null? more)
          (let loop ((i (- (vector-length v) 1))) (cond ((< i 0) #f) ((ok? (vector-ref v i)) i) (else (loop (- i 1)))))
          (let ((vs (cons v more)))
            (let loop ((i (- (same-length "vector-index-right" v more) 1)))
              (cond ((< i 0) #f) ((apply ok? (refs vs i)) i) (else (loop (- i 1))))))))
    (define (vector-skip ok? v . more)
      (if (null? more)
          (vector-index (lambda (x) (not (ok? x))) v)
          (apply vector-index (lambda l (not (apply ok? l))) v more)))
    (define (vector-skip-right ok? v . more)
      (if (null? more)
          (vector-index-right (lambda (x) (not (ok? x))) v)
          (apply vector-index-right (lambda l (not (apply ok? l))) v more)))
    (define (vector-binary-search v x compare)
      (let loop ((start 0) (end (vector-length v)))
        (if (= start end)
            #f
            (let* ((i (quotient (+ start end) 2)) (order (compare (vector-ref v i) x)))
              (cond ((= order 0) i) ((< order 0) (loop (+ i 1) end)) (else (loop start i)))))))
    (define (vector-any ok? v . more)
      (if (null? more)
          (let ((n (vector-length v)))
            (let loop ((i 0)) (if (= i n) #f (or (ok? (vector-ref v i)) (loop (+ i 1))))))
          (let ((n (shortest v more)) (vs (cons v more)))
            (let loop ((i 0)) (if (= i n) #f (or (apply ok? (refs vs i)) (loop (+ i 1))))))))
    (define (vector-every ok? v . more)
      (if (null? more)
          (let ((n (vector-length v)))
            (let loop ((i 0) (last #t)) (if (= i n) last (let ((x (ok? (vector-ref v i)))) (and x (loop (+ i 1) x))))))
          (let ((n (shortest v more)) (vs (cons v more)))
            (let loop ((i 0) (last #t)) (if (= i n) last (let ((x (apply ok? (refs vs i)))) (and x (loop (+ i 1) x))))))))
    ;; The others are put at the end, the first one last, and then turned round.
    (define (vector-partition ok? v)
      (let* ((n (vector-length v)) (new (make-vector n)))
        (let loop ((i 0) (yes 0) (no n))
          (cond ((= i n) (vector-reverse! new yes n) (values new yes))
                ((ok? (vector-ref v i)) (vector-set! new yes (vector-ref v i)) (loop (+ i 1) (+ yes 1) no))
                (else (vector-set! new (- no 1) (vector-ref v i)) (loop (+ i 1) yes (- no 1)))))))

    ;; ---- Changes

    (define (vector-swap! v i j)
      (let ((x (vector-ref v i))) (vector-set! v i (vector-ref v j)) (vector-set! v j x)))
    (define (vector-reverse! v . range)
      (%with-range 'vector-reverse! range (vector-length v)
        (lambda (start end)
          (let loop ((i start) (j (- end 1))) (when (< i j) (vector-swap! v i j) (loop (+ i 1) (- j 1)))))))
    (define (vector-reverse-copy! to at from . range)
      (%with-range 'vector-reverse-copy! range (vector-length from)
        (lambda (start end)
          (%with-range 'vector-reverse-copy! (list at (+ at (- end start))) (vector-length to)
            (lambda (at to-end)
              (if (and (eq? to from) (< at end) (< start to-end))
                  (vector-reverse-copy! to at (vector-copy from start end))
                  (let loop ((i at) (j (- end 1)))
                    (when (< i to-end) (vector-set! to i (vector-ref from j)) (loop (+ i 1) (- j 1))))))))))

    ;; ---- Lists

    (define (reverse-vector->list v . range)
      (%with-range 'reverse-vector->list range (vector-length v)
        (lambda (start end) (let loop ((i start) (l '())) (if (= i end) l (loop (+ i 1) (cons (vector-ref v i) l)))))))
    (define (reverse-list->vector l)
      (let* ((n (length l)) (v (make-vector n)))
        (let loop ((i (- n 1)) (l l)) (if (< i 0) v (begin (vector-set! v i (car l)) (loop (- i 1) (cdr l)))))))))
