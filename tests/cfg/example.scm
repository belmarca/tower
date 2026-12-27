;; Procedures of all shapes, for tests/cfg/run.sh: a call and its return point, a loop, a test in a loop, a closure, case-lambda, an unknown call.
(define (count l)
  (if (pair? l)
      (+ 1 (count (cdr l)))
      0))

(define (largest v)
  (let loop ((i 0) (m 0))
    (if (= i (vector-length v))
        m
        (loop (+ i 1)
              (if (> (vector-ref v i) m) (vector-ref v i) m)))))

(define (counter n)
  (lambda (step)
    (set! n (+ n step))
    n))

(define area
  (case-lambda
    ((side) (area side side))
    ((width height) (* width height))))

(define (each f l)
  (when (pair? l)
    (f (car l))
    (each f (cdr l))))

(define (show x) (write x) (newline))

(show (count '(a b c)))
(show (largest (vector 3 1 4)))
(show ((counter 5) 2))
(show (area 2))
(each show '(1 2))
