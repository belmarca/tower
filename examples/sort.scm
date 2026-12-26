;;; sort.scm -- sort lines with the C library's qsort: a callback, and memory of C.
;;;
;;;     bin/tower --core examples/sort.scm -o sort && ./sort < file

(host-declare (c "#include <stdlib.h>" "#include <string.h>"))

;; An array of n indices. It is released when nobody uses it anymore.
(define-host-type indices (c "int *") (release (c "free")))

(define-host (make-indices (n size)) indices
  (c "int *v = malloc(n * sizeof *v + 1);"
     "for (size_t i = 0; i < n; i++) v[i] = i;"
     "return v;"))

(define-host (index-ref (v indices) (i size)) int (c "v[i]"))

;; qsort passes pointers to two elements. (ref int) says that we want the ints.
(define-host (sort-indices! (v indices) (n size) (compare (function ((ref int) (ref int)) int))) void
  (c "qsort(v, n, sizeof *v, (int (*)(const void *, const void *))compare);"))

(define-host (string-compare (a string) (b string)) int (c "strcmp"))

(define (sort-lines lines)
  (let* ((lines (list->vector lines)) (n (vector-length lines)) (v (make-indices n)))
    (sort-indices! v n (lambda (i j) (string-compare (vector-ref lines i) (vector-ref lines j))))
    (map (lambda (i) (vector-ref lines (index-ref v i))) (iota n))))

(define (read-lines)
  (let loop ((l '()))
    (let ((line (read-line)))
      (if (eof-object? line) (reverse l) (loop (cons line l))))))

(for-each print (sort-lines (read-lines)))
