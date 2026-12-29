(define-library (libraries asks)
  (export asked)
  (import (scheme base) (tower syntax) (libraries native))
  (begin (define-syntax asked (lambda (x) (syntax-case x () ((k) (datum->syntax #'k (two))))))))
