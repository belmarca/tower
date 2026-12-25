(define-library (stack)
  (export push! items count)
  (import (scheme base))
  (begin
    (define items-so-far '())
    (define (items) items-so-far)
    (define (count) (length items-so-far))          ; only for those who look for an error
    (define (push! x) (set! items-so-far (cons x items-so-far)))))
