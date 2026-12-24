;; What is particular to our eval. It must be the same in an executable, which contains
;; its own front end, as with `tower run', where it is that of the compiler.
(define-library (inside) (export one) (import (scheme base)) (begin (define one 1)))
(import (scheme base) (scheme eval) (scheme repl) (tower threads) (inside) (check))

(define of-the-program 2)
(define base (environment '(scheme base)))

;; It knows nothing about the program.
(check one => 1)
(check-error (environment '(inside)))
(check-error (eval 'of-the-program (interaction-environment)))
(check (eval '(begin (define of-the-program 3) of-the-program) (interaction-environment)) => 3)
(check of-the-program => 2)
;; Constants are the objects given.
(define data (list "a" 100000000000000000000 1/2))
(check (eq? (eval (list 'quote data) base) data) => #t)
(check (eval '(let loop ((i 0) (sum 0.)) (if (= i 4) (* sum (/ 1 2) (+ 1 2)) (loop (+ i 1) (+ sum i)))) base) => 9.)

;; With threads: in several at once, and of programs that use them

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
