;; A library whose procedures are written in C: for ../tower-host.scm.
(define-library (libraries points)
  (import (scheme base) (tower host))
  (export make-point point-x set-point-x! point? length-of define-twice)
  (begin
    (host-declare (c "#include <math.h>" "struct point { double x, y; };"))
    (define-host-struct point (c "struct point") (x double) (y double))
    (define-host (length-of (p point)) double (c "hypot(p->x, p->y)"))
    ;; The macro's own x and helper do not meet those of its user.
    (define-syntax define-twice
      (syntax-rules ()
        ((_ name type) (begin (define-host (helper (x type)) type (c "x + x"))
                              (define (name x) (helper x))))))))
