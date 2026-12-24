;; For 5-structure.scm: a library in a file, with state and an exported macro
;; that uses what is not exported.
(define-library (libraries counter)
  (export next! (rename current-value value) increment-twice! make-counter-list)
  (import (scheme base))
  (include "counter-body.scm")
  (begin
    (define-syntax increment-twice!
      (syntax-rules () ((_) (begin (increment!) (increment!)))))))
