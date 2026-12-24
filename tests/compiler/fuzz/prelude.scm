;; What the generated programs need: printing, a step limit, a runner.
;;
;; Each test prints "test N", then its value or its error, and what it logged.
;; Procedures are opaque, flonums are shown by their bits, and everything is cut
;; to a bounded size, since generated programs can build cyclic data.

(define (show x) (show-inside x 6))
(define (show-inside x depth)
  (cond ((flonum? x)
         (if (= x x)
             (begin (display "#fl") (display (flonum-high x)) (display ":") (display (flonum-low x)))
             (display "#nan")))
        ((procedure? x) (display "#<procedure>"))
        ((pair? x)
         (display "(")
         (let loop ((x x) (n 0))
           (cond ((or (= n 30) (<= depth 0)) (display "..."))
                 (else (show-inside (car x) (- depth 1))
                       (let ((rest (cdr x)))
                         (cond ((pair? rest) (display " ") (loop rest (+ n 1)))
                               ((null? rest) #f)
                               (else (display " . ") (show-inside rest (- depth 1))))))))
         (display ")"))
        ((vector? x)
         (display "#(")
         (let loop ((i 0))
           (if (< i (vector-length x))
               (if (or (= i 30) (<= depth 0)) (display "...")
                   (begin (show-inside (vector-ref x i) (- depth 1)) (display " ") (loop (+ i 1))))))
         (display ")"))
        ((point? x)
         (display "#<point ") (show-inside (list (point-x x) (point-y x) (point-z x)) (- depth 1)) (display ">"))
        ((condition? x)
         (display "#<condition ")
         (show-inside (list (condition-kind x) (condition-message x) (condition-irritants x)) (- depth 1))
         (display ">"))
        (else (write x))))

;; ---- Used by the tests ------------------------------------------------------------

(define-record point x y z)

(define trace '())
(define (note! x) (set! trace (cons x trace)) x)

;; Procedures that call themselves count their steps: a test can be long, but not endless.
(define steps 0)
(define (tick)
  (set! steps (- steps 1))
  (if (< steps 0) (raise 'too-many-steps)))

;; Keep data small.
(define (cut l) (if (and (pair? l) (pair? (cdr l)) (> (length l) 40)) (list-head l 9) l))
(define (cut-string s) (if (> (string-length s) 60) (substring s 1 8) s))
(define (small n) (if (fixnum? n) (remainder n 10007) n))

(define (opaque x) (let ((v (vector x))) (vector-ref v 0)))
(define (compose f g) (lambda (x) (f (g x))))
(define (curry f x) (lambda (y) (f x y)))

;; For calls made before all globals have their values: the result, or the error as data.
(define (attempt thunk)
  (try thunk (lambda (c) (if (condition? c) (list 'failed (condition-kind c) (condition-irritants c)) c))))

;; Allocate a lot, keeping some: collections happen here and in what is called.
(define garbage '())
(define (churn n)
  (set! garbage '())
  (let loop ((i 0))
    (if (< i n)
        (begin (if (= (remainder i 16) 0) (set! garbage (cons (vector i (list i 1.5)) garbage))) (loop (+ i 1)))
        n)))

;; A procedure that returns, one at a time, the values given to `yield` by (body yield).
(define (generator body)
  (define return #f)
  (define (resume ignored) (body yield) (set! resume (lambda (ignored) (return 'done))) (return 'done))
  (define (yield x) (call/cc (lambda (k) (set! resume k) (return x))))
  (lambda () (call/cc (lambda (k) (set! return k) (resume 0)))))

;; ---- The runner -----------------------------------------------------------------------

(define first-test (let ((l (command-line))) (if (pair? l) (string->number (car l)) 0)))

(define (run-test number thunk)
  (if (<= first-test number)
      (begin
        (display "test ") (display number) (newline)
        (flush-output stdout)
        (set! steps 3000)
        (set! trace '())
        (let ((value (try (lambda () (let ((v (thunk))) (lambda () (display "value ") (show v))))
                          (lambda (c) (lambda () (display "error ") (show c))))))
          (value)
          (newline)
          (if (pair? trace) (begin (display "trace ") (show trace) (newline)))))))
