(define-library (stack)
  (export push! items)
  (import (scheme base))
  (begin
    (define items-so-far '())
    (define (items) items-so-far)
    (define (push! x) (set! items-so-far (cons x items-so-far)))))
