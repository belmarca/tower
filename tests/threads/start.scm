;; Threads and garbage from the first moment, while the other processors are still
;; starting. Short, to be run very often: see run.sh.
(define (sum l) (fold-left + 0 l))
(define (tree-fib n)
  (if (< n 2) n
      (let ((a (future (tree-fib (- n 1)))) (b (tree-fib (- n 2)))) (+ (touch a) b))))
(define (squares n) (sum (map thread-join (map (lambda (i) (spawn (lambda () (* i i)))) (iota n)))))

(let loop ((i 0))
  (if (< i 5)
      (if (and (= (squares 1000) 332833500) (= (tree-fib 15) 610))
          (loop (+ i 1))
          (begin (print "wrong result") (exit 1)))))
