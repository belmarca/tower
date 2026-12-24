;; Many threads doing everything at once, with results that can be checked.
;; The argument scales the amount of work (default 1).

(define scale (if (pair? (command-line)) (string->number (car (command-line))) 1))
(define failures 0)
(define (check name got wanted)
  (if (equal? got wanted)
      (begin (print "ok " name) (flush-output))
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

;; Sleeping: never less than asked. (In which order they wake up is up to the
;; load of the machine: a thread may start late.)
(check "sleep"
       (map thread-join
            (map (lambda (i) (spawn (lambda ()
                   (let ((start (%clock)))
                     (sleep (* i .02))
                     (if (>= (- (%clock) start) (* i 20000000)) i 'too-early)))))
                 '(5 1 4 2 3 0)))
       '(5 1 4 2 3 0))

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

;; Select: every value sent arrives once, whoever offers and whoever waits
(define (receive-by-select channels)     ; until the first is closed
  (let loop ((total 0) (count 0))
    (select
     ((receive x (car channels))
      (if (eof-object? x) (cons total count) (loop (+ total x) (+ count 1))))
     ((receive x (cadr channels)) (loop (+ total x) (+ count 1))))))
(for-each
 (lambda (capacity)
   (let* ((a (new-channel capacity)) (b (new-channel capacity)) (n (* 300 scale))
          (consumers
           (append
            (map (lambda (i) (spawn (lambda () (receive-by-select (list a b))))) (iota 3))
            (map (lambda (i) (spawn (lambda ()
                   (let loop ((total 0) (count 0))
                     (let ((x (channel-receive! a)))
                       (if (eof-object? x) (cons total count) (loop (+ total x) (+ count 1))))))))
                 (iota 2))))
          (producers
           (append
            ;; send to whichever takes it first
            (map (lambda (i) (spawn (lambda ()
                   (times n (lambda (j)
                     (select ((send a (+ (* i n) j)) 1) ((send b (+ (* i n) j)) 2)))))))
                 (iota 4))
            (map (lambda (i) (spawn (lambda ()
                   (times n (lambda (j) (channel-send! (if (even? j) a b) (+ (* (+ i 4) n) j)))))))
                 (iota 2)))))
     (for-each thread-join producers)
     ;; b may still have values on their way: only then close a.
     (let drain ((extra 0) (count 0))
       (select
        ((receive x b) (drain (+ extra x) (+ count 1)))
        (else
         (channel-close! a)
         (let ((l (map thread-join consumers)) (all (* 6 n)))
           (check (string-append "select, capacity " (number->string capacity))
                  (cons (+ extra (sum (map car l))) (+ count (sum (map cdr l))))
                  (cons (quotient (* all (- all 1)) 2) all))))))))
 '(0 1 10))

;; Both sides select; and one that offers to send and receive on one channel
(let* ((c (new-channel)) (n (* 500 scale))
       (l (map (lambda (i) (spawn (lambda ()
                 (let loop ((left n) (got 0) (sent 0))
                   (if (= left 0) (cons got sent)
                       (select ((send c 1) (loop (- left 1) got (+ sent 1)))
                               ((receive x c) (loop (- left 1) (+ got x) sent))
                               ;; the last one may have no partner left
                               ((timeout 0.2) (cons got sent))))))))
               (iota 6)))
       (r (map thread-join l)))
  (check "select on both sides" (sum (map car r)) (sum (map cdr r))))

(check "select: timeout, else, nothing left behind"
       (let ((c (new-channel)) (start (%clock)))
         (times 100 (lambda (i) (select ((receive x c) x) ((timeout 0.0001) 'late))))
         (let ((late (select ((receive x c) x) ((timeout 0.02) 'late))) (ns (- (%clock) start)))
           (list late (>= ns 20000000)
                 (select ((receive x c) x) (else 'nothing))
                 (begin (sleep 0.01) (vector-ref (channel-state c) 3)))))     ; the last offer may come and go after the timeout
       '(late #t nothing (())))
;; Waiting in a loop made of tail calls must let others run (and collect)
(define done (vector #f))
(define (wait-until-done) (if (vector-ref done 0) 'done (wait-until-done)))
(spawn (lambda () (iota 100000) (vector-set! done 0 #t)))
(check "tail calls can be interrupted" (wait-until-done) 'done)

;; More ready threads than fit in a queue, next to some that are always ready:
;; everybody must have a turn, also on a single core
(check "no starvation"
       (let* ((stop #f)
              (busy (map (lambda (i) (spawn (lambda () (let loop () (if (not stop) (begin (thread-yield) (loop))))))) (iota 3)))
              (total (sum (map thread-join (map (lambda (i) (spawn (lambda () i))) (iota 2000))))))
         (set! stop #t)
         (for-each thread-join busy)
         total)
       1999000)

(define-record counter value)
(define (count! c)
  (let ((v (counter-value c))) (if (not (%record-cas! c 1 v (+ v 1))) (count! c))))

;; Interruptions that return leave no trace: threads that wait for values, compute,
;; sleep or yield are interrupted all the time, and nothing is lost
(let* ((c (new-channel 1)) (n (* 300 scale)) (stop #f) (counter (make-counter 0))
       (receivers (map (lambda (i) (spawn (lambda ()
                         (let loop ((total 0))
                           (let ((x (channel-receive! c)))
                             (if (eof-object? x) total
                                 (begin (if (= (remainder x 16) 0) (sleep 0.0001))
                                        (loop (+ total x)))))))))
                       (iota 3)))
       (senders (map (lambda (i) (spawn (lambda () (times n (lambda (j) (sum (iota 20)) (channel-send! c (+ (* i n) j)))))))
                     (iota 3)))
       (victims (append receivers senders))
       (interrupters
        (map (lambda (i) (spawn (lambda ()
               (let loop ((l victims) (done 0))
                 (cond (stop done)
                       ((null? l) (thread-yield) (loop victims done))
                       (else
                        (loop (cdr l)
                              (if (thread-interrupt! (car l) (lambda () (count! counter)))
                                  (+ done 1) done))))))))
             (iota 2))))
  (for-each thread-join senders)
  (channel-close! c)
  (let ((total (sum (map thread-join receivers))) (all (* 3 n)))
    (set! stop #t)
    (check "interruptions change nothing" total (quotient (* all (- all 1)) 2))
    (let ((wanted (sum (map thread-join interrupters))))
      (check "each interruption happens once" (counter-value counter) wanted))))

;; Procedures with direct versions (docs/DIRECT.md) in all threads at once: time slices end, others
;; ask for a collection and interrupt, while the calls are on the stack of C. One of them
;; meets flonums, so all threads share its pause. `mark!' would show an effect that happens twice.
(define (direct-fib n) (if (< n 2) n (+ (direct-fib (- n 1)) (direct-fib (- n 2)))))
(define (direct-tree d x) (if (= d 0) x (cons (direct-tree (- d 1) x) (direct-tree (- d 1) (+ x 1)))))
(define (tree-sum t) (if (pair? t) (+ (tree-sum (car t)) (tree-sum (cdr t))) t))
(define (deep-sum n) (if (= n 0) 0 (+ n (deep-sum (- n 1)))))
(define (mark! v d)
  (let ((x (+ 1 (vector-ref v 0))) (e (- d 1)))
    (if (= d 0)
        (begin (vector-set! v 0 x) 1)
        (begin (vector-set! v 0 x) (+ (mark! v e) (mark! v e))))))
(define (deep-pairs n t) (if (= n 0) (tree-sum t) (- (deep-pairs (- n 1) (cons 1 t)) (deep-pairs 0 0) 1)))
(define (direct-work i)
  (let ((v (vector 0)))
    (list (direct-fib (+ 15 (remainder i 3))) (direct-fib (if (= (remainder i 4) 0) 12. 12))
          (tree-sum (direct-tree 11 i)) (deep-sum (* 3000 (+ 1 (remainder i 5))))
          (mark! v 11) (vector-ref v 0) (deep-pairs 2000 i))))
(define (work-results i)                 ; the same, computed by formulas
  (let ((n (* 3000 (+ 1 (remainder i 5)))))
    (list (vector-ref '#(610 987 1597) (remainder i 3)) (if (= (remainder i 4) 0) 144. 144)
          (+ (* 2048 i) (* 11 1024)) (quotient (* n (+ n 1)) 2) 2048 4095 i)))
(let* ((stop #f) (counter (make-counter 0)) (n (* 24 scale))
       (workers (map (lambda (i) (spawn (lambda ()
                       (let loop ((k 0) (wrong '()))
                         (if (= k 8) wrong
                             (let ((got (direct-work (+ i k))) (wanted (work-results (+ i k))))
                               (loop (+ k 1) (if (equal? got wanted) wrong (list got 'wanted wanted)))))))))
                     (iota n)))
       (interrupters
        (map (lambda (i) (spawn (lambda ()
               (let loop ((l workers) (done 0))
                 (cond (stop done)
                       ((null? l) (thread-yield) (loop workers done))
                       (else (loop (cdr l) (if (thread-interrupt! (car l) (lambda () (direct-fib 5) (count! counter)))
                                               (+ done 1) done))))))))
             (iota 2)))
       (wrong (filter pair? (map thread-join workers))))
  (set! stop #t)
  (check "direct functions" (if (null? wrong) '() (car wrong)) '())
  (let ((wanted (sum (map thread-join interrupters))))
    (check "direct functions: each interruption happens once" (counter-value counter) wanted)))

;; A deadlock is an error of the main thread, which can go on. (A timer that
;; is no longer needed does not hide it.)
(let ((c (new-channel 1)))
  (channel-send! c 1)
  (spawn (lambda () (sleep 0.01) (channel-send! c 2)))
  (check "select cancels its timer"
         (list (channel-receive! c) (select ((receive x c) x) ((timeout 1000) 'late)))
         '(1 2)))
(check "deadlock"
       (map (lambda (i) (try (lambda () (channel-receive! (new-channel))) condition-kind)) '(1 2 3))
       '(deadlock deadlock deadlock))

;; Interruptions that do not return: threads ended while they wait, sleep or run
(define (endless i)
  (case (remainder i 4)
    ((0) (channel-receive! (new-channel)))
    ((1) (sleep 1000))
    ((2) (let loop ((n 0)) (loop (wrap+ n 1))))
    (else (select ((receive x (new-channel)) x) ((timeout 1000) 0)))))
(check "threads can be ended"
       (let* ((started (new-channel 200))
              (l (map (lambda (i) (spawn (lambda ()
                        (try (lambda () (channel-send! started i) (endless i)) (lambda (c) (cons c i))))))
                      (iota 200))))
         (times 200 (lambda (i) (channel-receive! started)))
         (for-each (lambda (t) (thread-raise! t 'enough)) l)
         (map thread-join l))
       (map (lambda (i) (cons 'enough i)) (iota 200)))

;; Threads that are ended while they wait for a mutex, have it, or wait without it for
;; a notification: it is free afterwards, and those who are left get it
(check "threads can be ended around a mutex"
       (let* ((m (new-mutex)) (room (new-waiting-room)) (counter (make-counter 0)) (started (new-channel 60))
              (body (lambda (i) (lambda ()
                      (channel-send! started i)
                      (let loop ()
                        (with-mutex m
                          (thread-yield)
                          (if (= (remainder i 3) 0) (wait-in! room m))
                          (thread-yield))
                        (loop)))))
              (l (map (lambda (i) (spawn (lambda () (try (body i) (lambda (c) (count! counter) c))))) (iota 60))))
         (times 60 (lambda (i) (channel-receive! started)))
         (for-each (lambda (t) (thread-raise! t 'enough) (thread-yield)) l)
         (list (every (lambda (x) (eq? x 'enough)) (map thread-join l))
               (counter-value counter)
               (with-mutex m 'free)
               (mutex-owner m)))
       '(#t 60 free #f))

;; An error inside of with-mutex finds the mutex locked, also if it comes while waiting
(check "wait-in! gives the mutex back when it is left by an error"
       (let* ((m (new-mutex)) (room (new-waiting-room)) (c (new-channel))
              (t (spawn (lambda ()
                   (with-mutex m
                     (channel-send! c 'ready)
                     (try (lambda () (wait-in! room m)) (lambda (e) (eq? (mutex-owner m) (current-thread)))))))))
         (channel-receive! c) (with-mutex m 'it-waits) (thread-raise! t 'stop)
         (list (thread-join t) (mutex-owner m)))
       '(#t #f))

;; The timer of a thread that was ended in its sleep does not hide a deadlock
(check "nothing is left of a sleep"
       (let ((t (spawn (lambda () (try (lambda () (sleep 1000)) (lambda (c) c))))) (start (%clock)))
         (sleep 0.01)
         (thread-raise! t 'up)
         (list (thread-join t)
               (try (lambda () (channel-receive! (new-channel))) condition-kind)
               (< (- (%clock) start) 100000000000)))
       '(up deadlock #t))

;; Interrupt an interruption that waits; then all go on
(check "interruptions inside of each other"
       (let* ((c (new-channel 1)) (inner (new-channel)) (log (new-channel 10))
              (t (spawn (lambda () (channel-receive! c)))))
         (thread-interrupt! t (lambda () (channel-send! log (list 'first (channel-receive! inner)))))
         (thread-interrupt! t (lambda () (channel-send! log 'second)))
         (let ((second (channel-receive! log)))
           (channel-send! c 'value)     ; while it cannot take it
           (channel-send! inner 1)
           (let* ((first (channel-receive! log)) (value (thread-join t)))
             (list second first value (thread-interrupt! t (lambda () #f))))))
       '(second (first 1) value #f))

;; An interruption that arrives while its thread is about to wait, and then finds that it
;; need not: it is noticed all the same, although the thread never waits after that
(check "a request that comes at a bad moment"
       (let* ((inside #f) (asked #f) (noticed #f)
              (until (lambda (done? seconds)
                       (let ((end (+ (%clock) (* seconds 1000000000))))
                         (let loop () (cond ((done?) #t) ((> (%clock) end) #f) (else (loop)))))))
              (t (spawn (lambda ()
                   (%suspend (lambda (me)
                     (set! inside #t)
                     (until (lambda () asked) 1)        ; with one processor, that does not happen
                     (until (lambda () #f) 0.01)
                     'no-need-to-wait))
                   (until (lambda () noticed) 5)))))
         (until (lambda () (thread-yield) inside) 5)
         (thread-interrupt! t (lambda () (set! noticed #t)))
         (set! asked #t)
         (thread-join t))
       #t)

;; An interruption that receives something itself, just when its thread has been given a value
(check "a value on its way survives an interruption"
       (map (lambda (i)
              (let* ((c (new-channel)) (inner (new-channel 1)) (t (spawn (lambda () (channel-receive! c)))))
                (channel-send! inner 'other)
                (thread-yield)
                (channel-send! c i)
                (thread-interrupt! t (lambda () (channel-receive! inner)))
                (thread-join t)))
            (iota 100))
       (iota 100))

;; A thread is ended by an error while it hands a value to another, whom nobody interrupts: that one wakes up.
;; (Without %hold! in %try-send, 3 of 20000 did not, on 16 cores; make check-schedules finds that for sure.)
(let ((report %report-thread-error))
  (set! %report-thread-error (lambda (t c) #f))
  (check "a sender ended while it hands over a value"
         (every (lambda (i)
                  (let* ((c (new-channel 1)) (r (spawn (lambda () (channel-receive! c)))))
                    (let wait () (if (not (channel? (thread-waits-for r))) (begin (thread-yield) (wait))))
                    (let ((t (spawn (lambda () (channel-send! c 1)))))
                      (thread-raise! t 'enough)
                      (try (lambda () (thread-join t)) (lambda (c) c))
                      (channel-send! c 2)
                      (and (memv (thread-join r) '(1 2)) #t))))
                (iota (* 1000 scale)))
         #t)
  (set! %report-thread-error report))

;; What comes while interruptions are held back is noticed at the end, not before and not never
(check "interruptions held back"
       (let* ((inside #f) (asked #f) (noticed #f)
              (until (lambda (done? seconds)
                       (let ((end (+ (%clock) (inexact->exact (floor (* seconds 1e9))))))
                         (let loop () (cond ((done?) #t) ((> (%clock) end) #f) (else (loop)))))))
              (t (spawn (lambda ()
                   (%hold!)
                   (%hold!)
                   (set! inside #t)
                   (until (lambda () asked) 1)          ; with one processor, that does not happen
                   (until (lambda () #f) 0.01)
                   (%let-go!)
                   (let ((early noticed))
                     (%let-go!)
                     (list early (until (lambda () noticed) 5)))))))
         (until (lambda () (thread-yield) inside) 5)
         (thread-interrupt! t (lambda () (set! noticed #t)))
         (set! asked #t)
         (thread-join t))
       '(#f #t))

;; A second error comes while the first ends the thread: that is all it does
(let ((report %report-thread-error))
  (set! %report-thread-error (lambda (t c) (thread-yield)))
  (check "two errors for one thread"
         (every (lambda (i)
                  (let ((t (spawn (lambda () (let loop () (thread-yield) (loop))))))
                    (thread-raise! t 'enough)
                    (thread-raise! t 'enough)
                    (eq? (try (lambda () (thread-join t)) (lambda (c) c)) 'enough)))
                (iota (* 1000 scale)))
         #t)
  (set! %report-thread-error (lambda (t c) (error "the report fails")))
  (check "an error in the report of an error"
         (try (lambda () (thread-join (spawn (lambda () (raise 'enough))))) condition-message)
         "the report fails")
  (set! %report-thread-error report))

(print (if (= failures 0) "threads: all good" "threads: FAILURES"))
(exit (if (= failures 0) 0 1))
