;; Two positions in known data that move independently: a version for each pair, 160000.
(define-macro (numbers n) (list 'quote (list->vector (iota n))))
(define (walk i j)
  (let* ((c (read-byte)) (x (vector-ref (numbers 400) i)) (y (vector-ref (numbers 400) j)))
    (cond ((eof-object? c) (print x " " y))
          ((= c 32) (walk (if (< i 399) (+ i 1) 0) j))
          (else (walk i (if (< j 399) (+ j 1) 0))))))
(specialized (walk 0 0))
