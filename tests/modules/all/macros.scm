(use "counter.scm")
(export square-of unrolled hidden nested swap!)

(define-macro (square-of x) (let ((v (gensym))) `(let ((,v ,x)) (* ,v ,v))))

;; Helpers that run while compiling, using a table and each other
(define (repeat n x) (if (= n 0) '() (cons (fresh x) (repeat (- n 1) x))))
(define (fresh x) (list prefix x 'limit))
(define prefix 'cons)
(define-macro (unrolled n x) `(list ,@(repeat n x)))

;; Names of this module that are not exported
(define (secret x) (list 'secret x))
(define-macro (as-secret x) `(,(own-name secret) ,x))
(define-macro (hidden x) `(,(own-name as-secret) (,(own-name secret) ,x)))
(define-macro (when-positive x . body) `(if (> ,x 0) (begin ,@body) #f))
(define (check x) (when-positive x 'positive))
(define-macro (nested x) (when-positive x `(,(own-name check) ,x)))

(define-macro (swap! a b) (let ((t (gensym))) `(let ((,t ,a)) (set! ,a ,b) (set! ,b ,t))))
(print "macros starts " (hidden (get-count)))
