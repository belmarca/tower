;; Many threads doing everything at once, with results that can be checked.
;; The argument scales the amount of work (default 1).

(define scale (if (pair? (command-line)) (string->number (car (command-line))) 1))
(define failures 0)
(define (check name got wanted)
  (if (equal? got wanted)
      (print "ok " name)
      (begin (set! failures (+ failures 1))
             (print "FAILED " name)
             (write-limited (list 'got got 'wanted wanted) stdout 4 20)
             (newline))))
(define (times n f) (let loop ((i 0)) (if (< i n) (begin (f i) (loop (+ i 1))))))
(define (sum l) (fold-left + 0 l))

;; Thousands of short threads
(check "spawn and join"
       (sum (map thread-join (map (lambda (i) (spawn (lambda () (* i i)))) (iota (* 5000 scale)))))
       (sum (map (lambda (i) (* i i)) (iota (* 5000 scale)))))

;; A tree of threads, each waiting for its children
(define (tree-fib n)
  (if (< n 2) n
      (let ((a (future (tree-fib (- n 1)))) (b (tree-fib (- n 2)))) (+ (touch a) b))))
(check "tree of futures" (tree-fib 18) 2584)

;; A counter protected by a mutex, not atomic otherwise
(define counter 0)
(define m (new-mutex))
(define (increment!)
  (mutex-lock! m)
  (let ((v counter)) (if (eq? 0 (remainder v 64)) (thread-yield)) (set! counter (+ v 1)))
  (mutex-unlock! m))
(for-each thread-join
          (map (lambda (i) (spawn (lambda () (times (* 500 scale) (lambda (i) (increment!)))))) (iota 20)))
(check "mutex" counter (* 10000 scale))

;; Several producers and consumers, for several capacities
(for-each
 (lambda (capacity)
   (let* ((c (new-channel capacity)) (n (* 500 scale))
          (consumers (map (lambda (i) (spawn (lambda ()
                            (let loop ((total 0) (count 0))
                              (let ((x (channel-receive! c)))
                                (if (eof-object? x) (cons total count)
                                    (loop (+ total (car x)) (+ count 1))))))))
                          (iota 5)))
          (producers (map (lambda (i) (spawn (lambda () (times n (lambda (j) (channel-send! c (list (+ (* i n) j))))))))
                          (iota 7))))
     (for-each thread-join producers)
     (channel-close! c)
     (let ((l (map thread-join consumers)) (all (* 7 n)))
       (check (string-append "channel of capacity " (number->string capacity))
              (cons (sum (map car l)) (sum (map cdr l)))
              (cons (quotient (* all (- all 1)) 2) all)))))
 '(0 1 3 100))

;; Values sent by one thread arrive in order
(let ((c (new-channel 2)) (n (* 2000 scale)))
  (spawn (lambda () (times n (lambda (i) (channel-send! c i))) (channel-close! c)))
  (let loop ((i 0))
    (let ((x (channel-receive! c)))
      (if (eof-object? x) (check "order" i n)
          (if (eq? x i) (loop (+ i 1)) (check "order" x i))))))

;; Garbage and deep stacks in all threads
(define (build n) (if (= n 0) '() (cons (make-vector 3 n) (build (- n 1)))))
(define (total l) (if (null? l) 0 (+ (vector-ref (car l) 1) (total (cdr l)))))
(check "garbage"
       (map thread-join
            (map (lambda (i) (spawn (lambda ()
                   (let loop ((j 0) (s 0))
                     (if (< j (* 20 scale)) (loop (+ j 1) (+ s (total (build (+ 1000 (* 100 i)))))) s)))))
                 (iota 16)))
       (map (lambda (i) (let ((n (+ 1000 (* 100 i)))) (* 20 scale (quotient (* n (+ n 1)) 2)))) (iota 16)))

;; Threads that never wait are interrupted: this ends only if they are.
(define flag #f)
(let ((l (map (lambda (i) (spawn (lambda () (let loop ((n 0)) (if flag n (loop (wrap+ n 1))))))) (iota 40))))
  (thread-join (spawn (lambda () (set! flag #t))))
  (for-each thread-join l)
  (check "preemption" #t #t))

;; Sleeping: in order of duration
(let* ((c (new-channel 100)))
  (for-each thread-join
            (map (lambda (i) (spawn (lambda () (sleep (* i .02)) (channel-send! c i)))) '(5 1 4 2 3 0)))
  (channel-close! c)
  (check "sleep" (let loop () (let ((x (channel-receive! c))) (if (eof-object? x) '() (cons x (loop)))))
         '(0 1 2 3 4 5)))

;; Condition variables: a barrier, many times
(let* ((n 8) (m (new-mutex)) (room (new-waiting-room)) (here 0) (round 0))
  (define (barrier!)
    (mutex-lock! m)
    (set! here (+ here 1))
    (if (= here n)
        (begin (set! here 0) (set! round (+ round 1)) (notify-all! room))
        (let ((r round)) (let loop () (if (= r round) (begin (wait-in! room m) (loop))))))
    (mutex-unlock! m))
  (for-each thread-join
            (map (lambda (i) (spawn (lambda () (times (* 100 scale) (lambda (j) (barrier!)))))) (iota n)))
  (check "barrier" round (* 100 scale)))

;; Parameters and errors belong to threads
(define p (make-parameter 0))
(check "parameters"
       (parameterize ((p 1))
         (let ((t (spawn (lambda () (let ((before (p))) (parameterize ((p 2)) (thread-yield) (list before (p))))))))
           (list (p) (thread-join t) (p))))
       '(1 (1 2) 1))
(check "errors"
       (sum (map (lambda (t) (try (lambda () (thread-join t)) (lambda (c) 1000)))
                 (begin
                   (map (lambda (i) (spawn (lambda () (try (lambda () (if (even? i) (car i) i)) (lambda (c) (- i))))))
                        (iota 1000)))))
       500)

;; Symbols interned by several threads at once are the same
(check "symbols"
       (let ((l (map thread-join
                     (map (lambda (i) (spawn (lambda ()
                            (map (lambda (j) (string->symbol (string-append "sym" (number->string j)))) (iota 1000)))))
                          (iota 8)))))
         (every (lambda (x) (equal? x (car l))) l))
       #t)

;; Waiting in a loop made of tail calls must let others run (and collect)
(define done (vector #f))
(define (wait-until-done) (if (vector-ref done 0) 'done (wait-until-done)))
(spawn (lambda () (iota 100000) (vector-set! done 0 #t)))
(check "tail calls can be interrupted" (wait-until-done) 'done)

(print (if (= failures 0) "threads: all good" "threads: FAILURES"))
(exit (if (= failures 0) 0 1))
