;; `tower run' knows only the names of procedures in another module, if they are not small: the
;; program is right, the compiler says that it could not do more. Compiled as a whole, it can.
(use "interpreter.scm")
(define factorial (specialize run '(if0 x 1 (* x (self (- x 1))))))
(define (f x) (specialized (list (+ x (count-to 100)) (count-to 2))))
(print (factorial 10) " " (f 1))
