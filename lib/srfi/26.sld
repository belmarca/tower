;;; SRFI 26: cut and cute. <> and <...> are known by their names, as `else' is.

(define-library (srfi 26)
  (export cut cute)
  (import (scheme base))
  (begin
    (define-syntax cut (syntax-rules () ((_ e ...) (collect () () () e ...))))
    (define-syntax cute (syntax-rules () ((_ e ...) (collect-early () () () e ...))))

    ;; (collect parameters bindings call rest ...): each slot makes a new parameter `x'.
    (define-syntax collect
      (syntax-rules (<> <...>)
        ((_ (p ...) () (f a ...)) (lambda (p ...) ((begin f) a ...)))       ; (begin f): f is an expression, not syntax
        ((_ (p ...) () (f a ...) <...>) (lambda (p ... . rest) (apply f a ... rest)))
        ((_ (p ...) () (a ...) <> . more) (collect (p ... x) () (a ... x) . more))
        ((_ ps () (a ...) e . more) (collect ps () (a ... e) . more))))
    (define-syntax collect-early
      (syntax-rules (<> <...>)
        ((_ (p ...) bindings (f a ...)) (let bindings (lambda (p ...) (f a ...))))
        ((_ (p ...) bindings (f a ...) <...>) (let bindings (lambda (p ... . rest) (apply f a ... rest))))
        ((_ (p ...) bindings (a ...) <> . more) (collect-early (p ... x) bindings (a ... x) . more))
        ((_ ps (b ...) (a ...) e . more) (collect-early ps (b ... (x e)) (a ... x) . more))))))
