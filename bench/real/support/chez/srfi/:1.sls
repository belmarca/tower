(library (srfi :1)
  (export fold fold-right reduce filter delete delete-duplicates find count any every append-map filter-map take split-at append-reverse
          iota cons* last)
  (import (except (chezscheme) iota find) (rename (only (chezscheme) list-head last-pair) (list-head take)))
  (include "lists.scm")
  (define (last l) (car (last-pair l)))
  (define iota
    (case-lambda
      ((n) (iota n 0))
      ((n start) (let loop ((k (- n 1)) (l '())) (if (< k 0) l (loop (- k 1) (cons (+ start k) l))))))))
