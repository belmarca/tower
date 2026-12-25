;; Imported at several phases by ../tower-syntax.scm. Its state exists once for each.
(define-library (libraries helpers)
  (export next! doubled if-even)
  (import (scheme base) (tower syntax))
  (begin
    (define count 0)
    (define greeting "a constant that is no static data")
    (define (next!) (set! count (+ count 1)) (if (string? greeting) count 'wrong))
    (define (doubled x) (syntax-case x () ((_ e) #'(let ((once e)) (list once once)))))      ; for transformers
    (define-syntax if-even
      (lambda (x)
        (syntax-case x ()
          ((_ n a b) (if (even? (syntax->datum #'n)) #'a #'b)))))))
