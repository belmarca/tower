(export sort-numbers cube-root call-twice)
(host-link (c "-lm"))
(host-declare (c "#include <stdlib.h>" "#include <math.h>" "int twice(int);"))
(define-host (cube-root (x double)) double (c "cbrt"))
(define-host (qsort! (v buffer) (count size) (compare (function ((ref double) (ref double)) int))) void
  (c "qsort(v, count, 8, (int (*)(const void *, const void *))compare);"))
(define-host (put! (v buffer) (i size) (x double)) void (c "((double *)v)[i] = x;"))
(define-host (get (v bytes) (i size)) double (c "((const double *)v)[i]"))

(define (sort-numbers l before?)
  (let ((v (make-string (* 8 (length l)) 0)))
    (for-each (lambda (x i) (put! v i x)) l (iota (length l)))
    (qsort! v (length l) (lambda (a b) (cond ((before? a b) -1) ((before? b a) 1) (else 0))))
    (map (lambda (i) (get v i)) (iota (length l)))))

(define-for-host (twice (n int)) int (c "twice") (* 2 n))
(define-host (call-twice (n int)) int calls-back (c "twice(n)"))
