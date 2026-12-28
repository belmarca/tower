;; Nobody starves. Threads of each kind (they wait for each other, are new, yield, compute) run for ever, far more of them than
;; processors; meanwhile, one of each kind has a task, and this program only ends if all of them get their turns.
;; See own_thread in runtime/c/scheduler.c. With an argument, also compare how much equal threads have done.

(define cores (%core-count))
(define go-on? #t)
(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
(define (times n f) (let loop ((i 0)) (if (< i n) (begin (f i) (loop (+ i 1))))))

;; Each of those that run for ever says when it has had its first turns.
(define m (new-mutex))
(define all-here (new-waiting-room))
(define expected 0)
(define (here! n) (if (= n 3) (with-mutex m (set! expected (- expected 1)) (if (= expected 0) (notify-all! all-here)))))

(define (compute) (let loop ((n 0)) (here! n) (if go-on? (begin (fib 10) (loop (+ n 1))) n)))
(define (yield) (let loop ((n 0)) (here! n) (if go-on? (begin (thread-yield) (loop (+ n 1))) n)))
(define (chat)                          ; two threads; they never wait for long
  (let* ((a (new-channel)) (b (new-channel))
         (t (spawn (lambda () (let loop () (let ((x (channel-receive! a))) (channel-send! b x) (if x (loop))))))))
    (let loop ((n 0)) (here! n) (channel-send! a go-on?) (if (channel-receive! b) (loop (+ n 1)) (begin (thread-join t) n)))))
(define (create) (let loop ((n 0)) (here! n) (if go-on? (begin (spawn (lambda () (fib 10))) (if (= 0 (remainder n 16)) (thread-yield)) (loop (+ n 1))) n)))

;; What must come to an end meanwhile
(define tasks
  (list (cons "compute" (lambda () (times 2000 (lambda (i) (fib 10)))))
        (cons "yield" (lambda () (times 20 (lambda (i) (thread-yield)))))
        (cons "sleep" (lambda () (times 20 (lambda (i) (sleep .001)))))
        (cons "talk" (lambda ()
                       (let ((c (new-channel)))
                         (spawn (lambda () (times 20 (lambda (i) (channel-send! c i)))))
                         (times 20 (lambda (i) (channel-receive! c))))))
        (cons "create" (lambda () (times 20 (lambda (i) (thread-join (spawn (lambda () i)))))))))

(define (among name . kinds)
  (set! go-on? #t)
  (set! expected (fold-left + 0 (map car kinds)))
  (let ((others (append-map (lambda (k) (map (lambda (i) (spawn (cdr k))) (iota (car k)))) kinds)))
    (for-each thread-join (map (lambda (t) (spawn (cdr t))) tasks))
    (with-mutex m (let wait () (if (> expected 0) (begin (wait-in! all-here m) (wait)))))
    (set! go-on? #f)
    (for-each thread-join others)
    (print "ok " name) (flush-output)))

(among "threads that compute" (cons (+ 1 (* 3 cores)) compute))
(among "threads that yield" (cons (+ 1 (* 3 cores)) yield))
(among "many threads that yield" (cons 1000 yield))
(among "threads that talk" (cons (+ 1 (* 2 cores)) chat))
(among "threads that create others" (cons 1 create))
(among "all kinds" (cons (* 2 cores) compute) (cons (* 2 cores) yield) (cons (* 2 cores) chat) (cons 1 create))

;; The numbers of threads do not divide, and all began on one processor.
(define (shares name n kind least)
  (set! go-on? #t)
  (set! expected 0)
  (let ((l (map (lambda (i) (spawn kind)) (iota n))))
    (sleep 1.5)
    (set! go-on? #f)
    (let* ((l (map thread-join l)) (mean (/ (exact->inexact (fold-left + 0 l)) n)) (share (/ (fold-left min (car l) l) mean)))
      (print (if (< share least) "FAILED: " "ok ") name ": the slowest has done " share " of the mean"))))
(if (pair? (command-line))
    (begin
      (shares "equal threads that compute" (+ 1 cores (quotient cores 3)) compute .6)
      (shares "2000 threads that yield" 2000 yield .3)))
(print "fair: done")
