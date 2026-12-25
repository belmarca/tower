;; A thread that waits in a loop for another one to change something sees the change, wherever it is.
;; GCC may read it once before the loop: it is the ticker, in runtime/c/scheduler.c, that makes us read it again.
(define variable #t)
(define pair (cons #t 0))
(define vec (vector #t))
(define late 0)

;; Threads that do nothing but wait have a processor each, if there are enough: nothing else interrupts them.
(define (see name wait stop!)
  (let ((t (spawn (lambda () (wait) 'seen))))
    (sleep .02)
    (stop!)
    (print name " " (thread-join t))))

(see "variable" (lambda () (let loop () (if variable (loop)))) (lambda () (set! variable #f)))
(see "pair" (lambda () (let loop () (if (car pair) (loop)))) (lambda () (set-car! pair #f)))
(see "vector" (lambda () (let loop () (if (vector-ref vec 0) (loop)))) (lambda () (vector-set! vec 0 #f)))
(let ((captured #t))
  (see "captured" (lambda () (let loop () (if captured (loop)))) (lambda () (set! captured #f))))
(see "number" (lambda () (let loop ((n 0)) (if (< late 1) (loop (+ n 1)) n))) (lambda () (set! late 1)))
