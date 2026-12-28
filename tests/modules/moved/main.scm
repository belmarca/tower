;; What a global variable and other places refer to stays the same object, whatever collections do.
(use "keys.scm")
(define (allocate n) (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (if (= 0 (remainder i 1000)) '() (cons i l))) l)))
(define rounds 100)
(let loop ((i 0) (same 0))
  (if (< i rounds)
      (let* ((x (vector i (list i))) (kept (list 'other x)))
        (change-key! x)
        (allocate 200000)                       ; 3 MB
        (loop (+ i 1) (if (and (key-among? kept) (eq? (car (vector-ref (cadr kept) 1)) i)) (+ same 1) same)))
      (begin (display (list same "of" rounds)) (newline))))
