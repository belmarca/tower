;;; Not a SRFI, but what several of them share: the optional arguments start and end.
(define-library (srfi ranges)
  (export with-range)
  (import (scheme base) (only (tower core) fixnum? %trap))
  (begin
    ;; Call (f start end) with the range given by the optional arguments l, for a sequence of n elements.
    (define (with-range who l n f)
      (let* ((start (if (pair? l) (car l) 0))
             (end (if (and (pair? l) (pair? (cdr l))) (cadr l) n)))
        (if (and (fixnum? start) (fixnum? end) (<= 0 start end n))
            (f start end)
            (%trap who start end))))))
