;; Variables called a: made by macros with gensym, and those of the program and of a primitive that
;; is used as a procedure. The seed and the compiler must make the same C of them: see run.sh.
(define-macro (my-or x y) (let ((a (gensym "a"))) `(let ((,a ,x)) (if ,a ,a ,y))))
(define (sum t a) (match t ((x . y) (sum y (sum x a))) (() a) (_ (+ a t))))
(define (find a l) (my-or (memq a l) (find a (vector->list (vector-ref (list->vector l) 0)))))
(write (list (sum '((1 . 2) 3) 0) (map cons '(1) '(2)) (find 3 '(#(3 4))) (eq? 'a (string->symbol "a"))))
(newline)
