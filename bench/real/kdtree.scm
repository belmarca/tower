;;; Points in space: a k-d tree over records, the nearest neighbours, all points in a ball or a box, clusters; checked
;;; against the search through all points.

(import (scheme base) (scheme inexact) (scheme write) (srfi 1) (srfi 132))

;;; ---- Points and trees

(define-record-type place (make-place name position) place? (name place-name) (position place-position))

;; Inner nodes have the place in the middle and the axis that divides the others.
(define-record-type node (make-node place axis left right) node?
  (place node-place) (axis node-axis) (left node-left) (right node-right))

(define (coordinate place axis) (vector-ref (place-position place) axis))

(define (distance-squared p q)
  (let ((n (vector-length p)))
    (let loop ((i 0) (sum 0.))
      (if (= i n)
          sum
          (loop (+ i 1) (+ sum (square (- (vector-ref p i) (vector-ref q i)))))))))

;; The axis in which the places reach farthest.
(define (widest-axis places)
  (let* ((dimensions (vector-length (place-position (car places))))
         (extent (lambda (axis)
                   (let loop ((places places) (low +inf.0) (high -inf.0))
                     (if (null? places)
                         (- high low)
                         (let ((x (coordinate (car places) axis)))
                           (loop (cdr places) (min low x) (max high x))))))))
    (let loop ((axis 1) (best 0) (width (extent 0)))
      (if (= axis dimensions)
          best
          (let ((w (extent axis)))
            (if (> w width) (loop (+ axis 1) axis w) (loop (+ axis 1) best width)))))))

(define (build-tree places)
  (if (null? places)
      #f
      (let* ((axis (widest-axis places))
             (sorted (list-sort (lambda (a b) (< (coordinate a axis) (coordinate b axis))) places))
             (middle (quotient (length sorted) 2)))
        (let-values (((left right) (split-at sorted middle)))
          (make-node (car right) axis (build-tree left) (build-tree (cdr right)))))))

(define (tree-depth tree)
  (if tree (+ 1 (max (tree-depth (node-left tree)) (tree-depth (node-right tree)))) 0))

(define (tree-fold f z tree)
  (if tree
      (tree-fold f (f (node-place tree) (tree-fold f z (node-left tree))) (node-right tree))
      z))

;;; ---- Searches

;; Two values: the place next to the position, and the square of its distance.
(define (nearest tree position good?)
  (let search ((tree tree) (best #f) (limit +inf.0))
    (if (not tree)
        (values best limit)
        (let* ((place (node-place tree))
               (d (distance-squared (place-position place) position))
               (offset (- (vector-ref position (node-axis tree)) (coordinate place (node-axis tree)))))
          (let-values (((best limit) (if (and (< d limit) (good? place)) (values place d) (values best limit)))
                       ((near far) (if (< offset 0) (values (node-left tree) (node-right tree)) (values (node-right tree) (node-left tree)))))
            (let-values (((best limit) (search near best limit)))
              (if (< (square offset) limit)
                  (search far best limit)
                  (values best limit))))))))

;; The k nearest, as a list of (distance . place), the nearest first.
(define (k-nearest tree position k)
  (define found '())                            ; the farthest first
  (define size 0)
  (define (insert entry l)
    (if (or (null? l) (>= (car entry) (car (car l))))
        (cons entry l)
        (cons (car l) (insert entry (cdr l)))))
  (define (offer! d place)
    (when (or (< size k) (< d (car (car found))))
      (set! found (insert (cons d place) found))
      (if (= size k)
          (set! found (cdr found))
          (set! size (+ size 1)))))
  (let search ((tree tree))
    (when tree
      (let* ((place (node-place tree))
             (offset (- (vector-ref position (node-axis tree)) (coordinate place (node-axis tree)))))
        (offer! (distance-squared (place-position place) position) place)
        (search (if (< offset 0) (node-left tree) (node-right tree)))
        (when (or (< size k) (< (square offset) (car (car found))))
          (search (if (< offset 0) (node-right tree) (node-left tree)))))))
  (map (lambda (entry) (cons (sqrt (car entry)) (cdr entry))) (reverse found)))

(define (for-each-in-ball f tree position radius)
  (let search ((tree tree))
    (when tree
      (let* ((place (node-place tree))
             (offset (- (vector-ref position (node-axis tree)) (coordinate place (node-axis tree)))))
        (when (<= (distance-squared (place-position place) position) (square radius)) (f place))
        (when (<= offset radius) (search (node-left tree)))
        (when (>= offset (- radius)) (search (node-right tree)))))))

(define (places-in-box tree low high)
  (define (inside? position)
    (let loop ((i 0))
      (or (= i (vector-length position))
          (and (<= (vector-ref low i) (vector-ref position i) (vector-ref high i))
               (loop (+ i 1))))))
  (let search ((tree tree) (found '()))
    (if (not tree)
        found
        (let* ((place (node-place tree)) (axis (node-axis tree)) (x (coordinate place axis))
               (found (if (inside? (place-position place)) (cons place found) found))
               (found (if (<= (vector-ref low axis) x) (search (node-left tree) found) found)))
          (if (<= x (vector-ref high axis)) (search (node-right tree) found) found)))))

;;; ---- Clusters: places are together if a chain of short steps leads from one to the other

(define (clusters tree places radius)
  (let ((number-of (make-vector (length places) #f)))
    (define (visit! place cluster)
      (let loop ((pending (list place)) (size 0))
        (cond ((null? pending) size)
              ((vector-ref number-of (place-name (car pending))) (loop (cdr pending) size))
              (else
               (let ((pending-now (cdr pending)))
                 (vector-set! number-of (place-name (car pending)) cluster)
                 (for-each-in-ball (lambda (p)
                                     (unless (vector-ref number-of (place-name p))
                                       (set! pending-now (cons p pending-now))))
                                   tree (place-position (car pending)) radius)
                 (loop pending-now (+ size 1)))))))
    (let loop ((places places) (cluster 0) (sizes '()))
      (cond ((null? places) (list-sort > sizes))
            ((vector-ref number-of (place-name (car places))) (loop (cdr places) cluster sizes))
            (else (loop (cdr places) (+ cluster 1) (cons (visit! (car places) cluster) sizes)))))))

;;; ---- The places

(define seed 271828)

(define (random-unit)
  (set! seed (modulo (* seed 48271) 2147483647))
  (/ (inexact seed) 2147483647.))

(define (random-position dimensions)
  (let ((v (make-vector dimensions)))
    (do ((i 0 (+ i 1))) ((= i dimensions) v)
      (vector-set! v i (* 100. (random-unit))))))

(define (near position spread)
  (let ((v (make-vector (vector-length position))))
    (do ((i 0 (+ i 1))) ((= i (vector-length v)) v)
      (vector-set! v i (+ (vector-ref position i) (* spread (- (+ (random-unit) (random-unit)) 1)))))))

;; Half of the places are around a few centres.
(define (random-places n dimensions)
  (let ((centres (let loop ((k 0) (centres '()))
                   (if (= k 12) centres (loop (+ k 1) (cons (random-position dimensions) centres))))))
    (let loop ((i 0) (places '()))
      (if (= i n)
          places
          (loop (+ i 1)
                (cons (make-place i (if (even? i) (random-position dimensions) (near (list-ref centres (modulo (quotient i 2) 12)) 8.)))
                      places))))))

;;; ---- Checks and output

(define (thousandths x) (/ (round (* 1000 x)) 1000))

(define (fixed x)
  (let ((n (exact (round (* 1000 x)))))
    (string-append (number->string (quotient n 1000)) "."
                   (string-copy (number->string (+ 1000 (remainder n 1000))) 1))))

(define (show . things) (for-each display things) (newline))

(define (search-all places position)
  (reduce (lambda (a b) (if (< (car a) (car b)) a b)) #f
          (map (lambda (p) (cons (distance-squared (place-position p) position) p)) places)))

(define (main n dimensions queries)
  (let* ((places (random-places n dimensions)) (tree (build-tree places)))
    (show n " places in " dimensions " dimensions, depth " (tree-depth tree) ", "
          (tree-fold (lambda (place count) (+ count 1)) 0 tree) " in the tree")
    (let loop ((k 0) (near-sum 0.) (ten-sum 0.) (in-boxes 0))
      (if (< k queries)
          (let ((position (random-position dimensions)))
            (let-values (((place d) (nearest tree position (lambda (place) (> (modulo (place-name place) 3) 0))))
                         ((any-place any-d) (nearest tree position (lambda (place) #t))))
              (when (= 0 (modulo k 500))
                (unless (eq? any-place (cdr (search-all places position))) (error "not the nearest" position)))
              (let ((ten (k-nearest tree position 10)))
                (unless (= (car (car ten)) (sqrt any-d)) (error "not the same distance" position))
                (loop (+ k 1) (+ near-sum (sqrt d)) (+ ten-sum (fold (lambda (e sum) (+ sum (car e))) 0. ten))
                      (+ in-boxes (length (places-in-box tree (vector-map (lambda (x) (- x 5.)) position)
                                                         (vector-map (lambda (x) (+ x 5.)) position))))))))
          (show "  nearest " (fixed (/ near-sum queries)) ", ten nearest " (fixed (/ ten-sum queries 10)) ", in the boxes " in-boxes)))
    (let ((sizes (clusters tree places (if (= dimensions 2) .5 2.5))))
      (show "  " (length sizes) " clusters, the largest " (take sizes 5)))))

(main 20000 2 3000)
(main 12000 3 2500)
