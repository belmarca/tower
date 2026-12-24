;;; parts.scm -- (export-library) makes the program large enough to be compiled in
;;; several parts: host code must be there once, and visible from all of them.

(export-library)
(host-declare (c "#include <string.h>" "static int calls;" "int not_static(void) { return ++calls; }"))
(define-host (count) int (c "not_static()"))
(define-host (count-again) int (c "(calls)"))
(define-host (call (f (function (int) int)) (x int)) int (c "f(x)"))
(define-host-constant most int (c "INT_MAX"))
(define-host-type block (c "char *") (release (c "free")))
(define-host (new-block (n size)) block (c "malloc"))
(define-for-host (twice (n int)) int (c "twice") (* n 2))
(define-host (call-twice (n int)) int calls-back (c "twice(n)"))
(count)
(print (list (count) (call (lambda (x) (+ x 1)) 5) most (block? (new-block 5)) (call-twice 4)))
(exit (if (equal? (list (count) (call-twice 4)) '(3 8)) 0 1))
