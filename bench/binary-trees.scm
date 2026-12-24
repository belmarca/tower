;; Allocate and drop many perfect binary trees while one large tree stays
;; alive (Computer Language Benchmarks Game): allocator and garbage collector.
;; A node is a pair of subtrees; the leaves are nodes without subtrees.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (make-tree depth)
  (if (= depth 0)
      (cons #f #f)
      (cons (make-tree (- depth 1)) (make-tree (- depth 1)))))

(define (count-nodes tree)
  (if (car tree)
      (+ 1 (count-nodes (car tree)) (count-nodes (cdr tree)))
      1))

(define (report count depth nodes)
  (display count) (display " trees of depth ") (display depth)
  (display ", nodes: ") (display nodes) (newline))

(define min-depth 4)

(define (main max-depth)
  (report 1 (+ max-depth 1) (count-nodes (make-tree (+ max-depth 1))))
  (let ((long-lived (make-tree max-depth)))
    (do ((depth min-depth (+ depth 2))) ((> depth max-depth))
      (let ((iterations (shift-left 1 (+ (- max-depth depth) min-depth))))
        (let loop ((i 0) (nodes 0))
          (if (< i iterations)
              (loop (+ i 1) (+ nodes (count-nodes (make-tree depth))))
              (report iterations depth nodes)))))
    (report 1 max-depth (count-nodes long-lived))))

(main (size-argument 16))
