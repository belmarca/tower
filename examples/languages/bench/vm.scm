;; The stack machine of bench/bytecode.scm and its program, Collatz sequences from 1 to 300000.
;; `run' is not written with specialization in mind; nothing in it was changed.
(define (top stack sp) (vector-ref stack (- sp 1)))
(define (second stack sp) (vector-ref stack (- sp 2)))
(define (push! stack sp x) (vector-set! stack sp x) (+ sp 1))
(define (replace-2! stack sp x) (vector-set! stack (- sp 2) x) (- sp 1))
(define (run code variables)
  (let ((stack (make-vector 16 0)))
    (let loop ((pc 0) (sp 0))
      (case (vector-ref code pc)
        ((0) (top stack sp))
        ((1) (loop (+ pc 2) (push! stack sp (vector-ref code (+ pc 1)))))
        ((2) (loop (+ pc 2) (push! stack sp (vector-ref variables (vector-ref code (+ pc 1))))))
        ((3) (vector-set! variables (vector-ref code (+ pc 1)) (top stack sp)) (loop (+ pc 2) (- sp 1)))
        ((4) (loop (+ pc 1) (replace-2! stack sp (+ (second stack sp) (top stack sp)))))
        ((5) (loop (+ pc 1) (replace-2! stack sp (* (second stack sp) (top stack sp)))))
        ((6) (loop (+ pc 1) (replace-2! stack sp (quotient (second stack sp) (top stack sp)))))
        ((7) (loop (+ pc 1) (replace-2! stack sp (remainder (second stack sp) (top stack sp)))))
        ((8) (loop (+ pc 1) (replace-2! stack sp (if (= (second stack sp) (top stack sp)) 1 0))))
        ((9) (loop (+ pc 1) (replace-2! stack sp (if (< (second stack sp) (top stack sp)) 1 0))))
        ((10) (loop (vector-ref code (+ pc 1)) sp))
        ((11) (loop (if (= (top stack sp) 0) (+ pc 2) (vector-ref code (+ pc 1))) (- sp 1)))
        (else (error "bad instruction" pc))))))
(define-macro (with-collatz f)           ; see bench/bytecode.scm
  `(,f '#(1 1 3 1 2 0 2 1 9 11 66 2 1 3 2 2 2 1 1 8 11 57 2 3 1 1 4 3 3 2 2 1 2 7 11 45
          2 2 1 2 6 3 2 10 15 2 2 1 3 5 1 1 4 3 2 10 15 2 1 1 1 4 3 1 10 4 2 3 0)
       (vector 300000 0 0 0)))

;;; interpreted
(define (start code variables) (run code variables))
(print (with-collatz start))

;;; specialized
(define-macro (start code variables) `(specialized (run ,code ,variables)))
(print (with-collatz start))

;;; by hand
(define (collatz n)
  (let next ((i 1) (steps 0))
    (if (< n i) steps
        (let inner ((x i) (steps steps))
          (if (= x 1) (next (+ i 1) steps)
              (inner (if (= (remainder x 2) 0) (quotient x 2) (+ (* x 3) 1)) (+ steps 1)))))))
(print (collatz 300000))
