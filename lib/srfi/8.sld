(define-library (srfi 8) (export receive) (import (scheme base))
  (begin
    (define-syntax receive
      (syntax-rules () ((_ formals e body ...) (call-with-values (lambda () e) (lambda formals body ...)))))))
