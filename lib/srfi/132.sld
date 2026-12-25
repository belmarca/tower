;;; SRFI 132: sort. All sorts are the same stable merge sort of a vector, which takes n - 1 comparisons if
;;; all is in order already. Lists are sorted in a vector too, which is faster than to change their pairs.
;;; vector-select!, vector-separate! and vector-find-median take O(n) on average: the pivots are chosen at random,
;;; the same ones each time.

(define-library (srfi 132)
  (export
    list-sorted? vector-sorted? list-sort list-stable-sort list-sort! list-stable-sort!
    vector-sort vector-stable-sort vector-sort! vector-stable-sort!
    list-merge list-merge! vector-merge vector-merge!
    list-delete-neighbor-dups list-delete-neighbor-dups! vector-delete-neighbor-dups vector-delete-neighbor-dups!
    vector-find-median vector-find-median! vector-select! vector-separate!)
  (import (scheme base) (only (tower core) %with-range))
  (begin

    (define (list-sorted? less? l)
      (or (null? l)
          (let loop ((x (car l)) (l (cdr l)))
            (or (null? l) (and (not (less? (car l) x)) (loop (car l) (cdr l)))))))
    (define (vector-sorted? less? v . range)
      (%with-range 'vector-sorted? range (vector-length v)
        (lambda (start end)
          (let loop ((i (+ start 1)))
            (or (>= i end) (and (not (less? (vector-ref v i) (vector-ref v (- i 1)))) (loop (+ i 1))))))))

    ;; ---- Sort

    ;; Both vectors have the same elements from start to end. Sort those of v; the others are changed too.
    (define (sort! less? v other start end)
      (define (insert! v start end)
        (let next ((i (+ start 1)))
          (when (< i end)
            (let ((x (vector-ref v i)))
              (let loop ((j i))
                (if (and (> j start) (less? x (vector-ref v (- j 1))))
                    (begin (vector-set! v j (vector-ref v (- j 1))) (loop (- j 1)))
                    (vector-set! v j x))))
            (next (+ i 1)))))
      (let sort ((v v) (other other) (start start) (end end))
        (if (< (- end start) 8)
            (insert! v start end)
            (let ((middle (quotient (+ start end) 2)))
              (sort other v start middle)
              (sort other v middle end)
              (if (less? (vector-ref other middle) (vector-ref other (- middle 1)))
                  (merge! less? v start other start middle other middle end)
                  (vector-copy! v start other start end))))))

    ;; Of equal elements, those of a come first.
    (define (merge! less? to at a start1 end1 b start2 end2)
      (if (= start1 end1)
          (vector-copy! to at b start2 end2)
          (if (= start2 end2)
              (vector-copy! to at a start1 end1)
              (let loop ((at at) (i start1) (x (vector-ref a start1)) (j start2) (y (vector-ref b start2)))
                (if (less? y x)
                    (let ((j (+ j 1)))
                      (vector-set! to at y)
                      (if (= j end2)
                          (vector-copy! to (+ at 1) a i end1)
                          (loop (+ at 1) i x j (vector-ref b j))))
                    (let ((i (+ i 1)))
                      (vector-set! to at x)
                      (if (= i end1)
                          (vector-copy! to (+ at 1) b j end2)
                          (loop (+ at 1) i (vector-ref a i) j y))))))))

    (define (vector-stable-sort! less? v . range)
      (%with-range 'vector-sort! range (vector-length v)
        (lambda (start end)
          (if (= start 0)
              (sort! less? v (vector-copy v 0 end) 0 end)
              (let ((part (vector-copy v start end)))
                (sort! less? part (vector-copy part) 0 (- end start))
                (vector-copy! v start part))))))
    (define (vector-stable-sort less? v . range)
      (let ((new (apply vector-copy v range)))
        (sort! less? new (vector-copy new) 0 (vector-length new))
        new))
    (define (list-stable-sort less? l)
      (if (or (null? l) (null? (cdr l)))
          l
          (let ((v (list->vector l)))
            (sort! less? v (vector-copy v) 0 (vector-length v))
            (vector->list v))))
    (define vector-sort! vector-stable-sort!)
    (define vector-sort vector-stable-sort)
    (define list-sort list-stable-sort)
    (define list-sort! list-stable-sort)
    (define list-stable-sort! list-stable-sort)

    ;; ---- Merge

    (define (list-merge less? a b)
      (cond ((null? a) b)
            ((null? b) a)
            ((less? (car b) (car a)) (cons (car b) (list-merge less? a (cdr b))))
            (else (cons (car a) (list-merge less? (cdr a) b)))))
    ;; `last' is the last pair of the result so far.
    (define (list-merge! less? a b)
      (define (join! last a b)            ; its cdr is a already
        (cond ((null? a) (set-cdr! last b))
              ((null? b) #f)
              ((less? (car b) (car a)) (set-cdr! last b) (join-b! b a (cdr b)))
              (else (join! a (cdr a) b))))
      (define (join-b! last a b)          ; its cdr is b
        (cond ((null? b) (set-cdr! last a))
              ((less? (car b) (car a)) (join-b! b a (cdr b)))
              (else (set-cdr! last a) (join! a (cdr a) b))))
      (cond ((null? a) b)
            ((null? b) a)
            ((less? (car b) (car a)) (join-b! b a (cdr b)) b)
            (else (join! a (cdr a) b) a)))

    (define (with-two-ranges who range a b f)
      (%with-range who range (vector-length a)
        (lambda (start1 end1)
          (%with-range who (if (and (pair? range) (pair? (cdr range))) (cddr range) '()) (vector-length b)
            (lambda (start2 end2) (f start1 end1 start2 end2))))))
    (define (vector-merge less? a b . ranges)
      (with-two-ranges 'vector-merge ranges a b
        (lambda (start1 end1 start2 end2)
          (let ((to (make-vector (+ (- end1 start1) (- end2 start2)))))
            (merge! less? to 0 a start1 end1 b start2 end2)
            to))))
    (define (vector-merge! less? to a b . options)
      (with-two-ranges 'vector-merge! (if (pair? options) (cdr options) '()) a b
        (lambda (start1 end1 start2 end2)
          (merge! less? to (if (pair? options) (car options) 0) a start1 end1 b start2 end2))))

    ;; ---- Neighbours that are equal

    (define (list-delete-neighbor-dups same? l)
      (if (null? l)
          l
          (let loop ((x (car l)) (l (cdr l)))
            (cond ((null? l) (list x))
                  ((same? x (car l)) (loop x (cdr l)))
                  (else (cons x (loop (car l) (cdr l))))))))
    (define (list-delete-neighbor-dups! same? l)
      (if (pair? l)
          (let loop ((last l) (rest (cdr l)))
            (cond ((null? rest) (set-cdr! last rest))
                  ((same? (car last) (car rest)) (loop last (cdr rest)))
                  (else (set-cdr! last rest) (loop rest (cdr rest))))))
      l)
    (define (vector-delete-neighbor-dups same? v . range)
      (let* ((new (apply vector-copy v range)) (end (vector-delete-neighbor-dups! same? new)))
        (if (= end (vector-length new)) new (vector-copy new 0 end))))
    (define (vector-delete-neighbor-dups! same? v . range)
      (%with-range 'vector-delete-neighbor-dups! range (vector-length v)
        (lambda (start end)
          (if (= start end)
              end
              (let loop ((last start) (i (+ start 1)))
                (cond ((= i end) (+ last 1))
                      ((same? (vector-ref v last) (vector-ref v i)) (loop last (+ i 1)))
                      (else (vector-set! v (+ last 1) (vector-ref v i)) (loop (+ last 1) (+ i 1)))))))))

    ;; ---- Selection, median

    ;; Bring to place k what would be there if v were sorted from start to end, with nothing larger before it and
    ;; nothing smaller behind it. In each round, what is smaller than the pivot goes before `low', what is larger
    ;; behind `high', and what is equal between them.
    (define (select! less? v k start end)
      (let select ((start start) (end end) (random 1))
        (if (> (- end start) 1)
            (let* ((random (modulo (+ (* random 1103515245) 12345) 2147483648))
                   (pivot (vector-ref v (+ start (modulo (quotient random 1024) (- end start))))))
              (let loop ((low start) (i start) (high end))
                (if (< i high)
                    (let ((x (vector-ref v i)))
                      (cond ((less? x pivot)
                             (vector-set! v i (vector-ref v low)) (vector-set! v low x) (loop (+ low 1) (+ i 1) high))
                            ((less? pivot x)
                             (vector-set! v i (vector-ref v (- high 1))) (vector-set! v (- high 1) x) (loop low i (- high 1)))
                            (else (loop low (+ i 1) high))))
                    (cond ((< k low) (select start low random))
                          ((>= k high) (select high end random)))))))))

    (define (vector-select! less? v k . range)
      (%with-range 'vector-select! range (vector-length v)
        (lambda (start end)
          (%with-range 'vector-select! (list k) (- end start 1) (lambda (k last) #f))
          (select! less? v (+ start k) start end)
          (vector-ref v (+ start k)))))
    (define (vector-separate! less? v k . range)
      (%with-range 'vector-separate! range (vector-length v)
        (lambda (start end)
          (%with-range 'vector-separate! (list k) (- end start) (lambda (k last) #f))
          (if (< 0 k (- end start)) (select! less? v (+ start k) start end)))))

    (define (average a b) (/ (+ a b) 2))
    (define (vector-find-median less? v default . mean)
      (let* ((v (vector-copy v)) (n (vector-length v)) (middle (quotient n 2)))
        (cond ((= n 0) default)
              (else
               (select! less? v middle 0 n)
               (if (odd? n)
                   (vector-ref v middle)
                   (let loop ((i 1) (largest (vector-ref v 0)))         ; of those before it
                     (cond ((< i middle) (loop (+ i 1) (if (less? largest (vector-ref v i)) (vector-ref v i) largest)))
                           (else ((if (pair? mean) (car mean) average) largest (vector-ref v middle))))))))))
    (define (vector-find-median! less? v default . mean)
      (let* ((n (vector-length v)) (middle (quotient n 2)))
        (vector-sort! less? v)
        (cond ((= n 0) default)
              ((odd? n) (vector-ref v middle))
              (else ((if (pair? mean) (car mean) average) (vector-ref v (- middle 1)) (vector-ref v middle))))))))
