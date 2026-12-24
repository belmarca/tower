;; Host code in several modules: types, callbacks, procedures called from C, a library.
(use "points.scm")
(use "sorting.scm")
(host-declare (c "static int successor(int x) { return x + 1; }"))
(define-host (next (n int)) int (c "successor"))
(define-host-type box (c "int *") (release (c "free")))
(define-host (new-box (n int)) box (c "int *p = malloc(sizeof *p); *p = n; return p;"))
(define-host (unbox (b box)) int (c "*b"))

(define p (make-point 3 4))
(define b (new-box 7))
(define (message thunk) (car (string-split (try thunk condition->string) #\#)))     ; without the address
(print (next 1) " " (norm p) " " (unbox b) " " (sort-numbers '(3. 1. 2.) <))
(print (length (map (lambda (i) (new-box i)) (iota 3000))) " " (norm p) " " (unbox b))
(print (map (lambda (f) (f p)) (list point? box?)) " " (map (lambda (f) (f b)) (list point? box?)))
(print (message (lambda () (norm b))))
(print (message (lambda () (unbox p))))
(print (map cube-root '(8. 0)) " " (call-twice 21))
