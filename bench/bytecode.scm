;; An interpreter for a small stack machine: instruction dispatch in a loop. The
;; program it runs counts the steps of the Collatz sequences from 1..n.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

;; Instructions, with their operand. Binary operations pop the right operand
;; first.
;;
;;     0 halt            stop; the result is the top of the stack
;;     1 push k          push the number k
;;     2 load i          push variable i
;;     3 store i         pop into variable i
;;     4 add   5 multiply   6 quotient   7 remainder
;;     8 equal   9 less  push 1 if true, 0 if false
;;    10 jump a          continue at address a
;;    11 jump-if a       pop; continue at address a unless it was 0
;;
;; Variables: 0 is n, 1 is i, 2 is x, 3 is steps.
(define collatz
  '#(
     1 1 3 1                      ;  0: push 1; store 1                                      i = 1
     2 0 2 1 9 11 66              ;  4: load 0; load 1; less; jump-if end                    while i <= n
     2 1 3 2                      ; 11: load 1; store 2                                        x = i
     2 2 1 1 8 11 57              ; 15: load 2; push 1; equal; jump-if next                    while x != 1
     2 3 1 1 4 3 3                ; 22: load 3; push 1; add; store 3                             steps += 1
     2 2 1 2 7 11 45              ; 29: load 2; push 2; remainder; jump-if odd                   if x is even
     2 2 1 2 6 3 2 10 15          ; 36: load 2; push 2; quotient; store 2; jump inner              x = x / 2
     2 2 1 3 5 1 1 4 3 2 10 15    ; 45: load 2; push 3; multiply; push 1; add; store 2; jump inner       else x = 3 x + 1
     2 1 1 1 4 3 1 10 4           ; 57: load 1; push 1; add; store 1; jump loop                i += 1
     2 3 0                        ; 66: load 3; halt                                         return steps
     ))

;; sp is the number of elements on the stack.
(define (top stack sp) (vector-ref stack (- sp 1)))
(define (second stack sp) (vector-ref stack (- sp 2)))

;; These return the new sp.
(define (push! stack sp x)
  (vector-set! stack sp x)
  (+ sp 1))
(define (replace-2! stack sp x)
  (vector-set! stack (- sp 2) x)
  (- sp 1))

(define (run code variables)
  (let ((stack (make-vector 16 0)))
    (let loop ((pc 0) (sp 0))
      (case (vector-ref code pc)
        ((0) (top stack sp))
        ((1) (loop (+ pc 2) (push! stack sp (vector-ref code (+ pc 1)))))
        ((2) (loop (+ pc 2)
                   (push! stack sp (vector-ref variables (vector-ref code (+ pc 1))))))
        ((3) (vector-set! variables (vector-ref code (+ pc 1)) (top stack sp))
             (loop (+ pc 2) (- sp 1)))
        ((4) (loop (+ pc 1) (replace-2! stack sp (+ (second stack sp) (top stack sp)))))
        ((5) (loop (+ pc 1) (replace-2! stack sp (* (second stack sp) (top stack sp)))))
        ((6) (loop (+ pc 1) (replace-2! stack sp (quotient (second stack sp) (top stack sp)))))
        ((7) (loop (+ pc 1) (replace-2! stack sp (remainder (second stack sp) (top stack sp)))))
        ((8) (loop (+ pc 1)
                   (replace-2! stack sp (if (= (second stack sp) (top stack sp)) 1 0))))
        ((9) (loop (+ pc 1)
                   (replace-2! stack sp (if (< (second stack sp) (top stack sp)) 1 0))))
        ((10) (loop (vector-ref code (+ pc 1)) sp))
        ((11) (loop (if (= (top stack sp) 0) (+ pc 2) (vector-ref code (+ pc 1)))
                    (- sp 1)))
        (else (error "bad instruction" pc))))))

(display (run collatz (vector (size-argument 100000) 0 0 0)))
(newline)
