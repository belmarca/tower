;; eval with (tower threads): in several threads at once, and of programs with threads
(import (scheme base) (scheme eval) (tower threads) (check))

(define (iota n) (do ((i (- n 1) (- i 1)) (l '() (cons i l))) ((< i 0) l)))
(define env (environment '(scheme base) '(tower threads)))
(check (parallel-map (lambda (i) (eval `(let-values (((a b) (values ,i 1))) (cond ((= a 0) 'zero) (else (+ a b)))) env)) (iota 30))
       => (cons 'zero (map (lambda (i) (+ i 2)) (iota 29))))
(check (eval '(let ((c (new-channel)) (m (new-mutex)))
                (future (with-mutex m (channel-send! c 'x)))
                (list (select ((receive y c) y) ((timeout 5) 'late)) (parallel 1 2)))
             env)
       => '(x (1 2)))
(finish)
