;; What modules can do. The output is the same in whatever way this is compiled.
(use "counter.scm")
(use "a/util.scm")
(use "b/util.scm" b-name twice)
(use "facade.scm")
(use "macros.scm")
(use "prims.scm")

(print "main starts")

;; Variables: constants, assigned here and there
(print limit " " count " " (next!) " " (next!) " " count)
(set! count 10)
(print (next!) " " count " " (get-count))

;; Two files with the same name; both use private procedures called `name'
(print (a-name) " " (b-name) " " (twice 4))

;; Our own definitions win: over the library's, and over those of a module
(define (filter x) (list 'my-filter x))
(define (shadowed) 'mine)
(print (filter 1) " " (evens '(1 2 3 4)) " " (shadowed) " " (counter#shadowed))

;; Names passed on by facade.scm, which has them from shapes.scm
(define s (make-square 3))
(print (area s) " " (square? s) " " (square-side s) " " (map area (list s (make-square 4))))
(set-square-side! s 5)
(print (area s) " " (eq? shapes-made shapes-made) " " (length shapes-made))

(define (sum-list l) (fold-left sum-of 0 l))
;; Procedures that call what they are given, and rest parameters
(print (twice-map (lambda (x) (* x limit)) '(1 2 3)) " " (sum-of) " " (sum-of 1 2 3) " " (sum-list '(4 5)))
(print (norm 3. 4.) " " (norm 3 4))

;; Macros: with helpers, private names, and other macros
(define-macro (our-square x) `(square-of ,x))
(print (square-of (+ 1 2)) " " (our-square 5) " " (unrolled 3 'x) " " (hidden 7) " " (nested 2))
(define other 'other)
(swap! count other)
(print count " " (get-count) " " other)
(swap! count other)

;; A primitive and `apply' defined by a module
(print (quotient 7 2) " " (map quotient '(9 8) '(2 3)) " " (apply 'f 'x))

;; Closures and threads across modules
(define c (make-counter 5))
(c) (c)
(print (c) " " (thread-join (spawn (lambda () (c)))) " " (sum-of (get-count) limit))
(print (try (lambda () (area 'no-square)) condition->string))
