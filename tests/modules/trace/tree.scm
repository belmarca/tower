(use "sub/check.scm")
(export make-node fold-tree depth)
(define-record node left value right)

(define (fold-tree f tree)
  (if (not tree) 0
      (f (fold-tree f (node-left (check-node tree node?))) (fold-tree f (node-right tree)))))
(define (depth tree) (fold-tree (lambda (a b) (+ 1 (max a b))) tree))
