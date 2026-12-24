(export check-node)

(define (check-node x ok?)
  (let loop ((tries 3))
    (cond ((ok? x) x)
          ((= tries 0) (error "not a node:" x))
          (else (loop (- tries 1))))))
