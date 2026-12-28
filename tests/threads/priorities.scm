;; Priorities under load (lib/priorities.scm, and the heap in runtime/c/scheduler.c): threads whose priorities others change all the
;; time, while they wait for mutexes, some of them with a time limit, sleep, yield, compute and send messages. Nobody may be
;; forgotten, and when it is over nobody has a priority that was lent. See run.sh.
(define rounds 60)
(define workers 24)
(define failures 0)
(define (check name good?) (if (not good?) (begin (set! failures (+ failures 1)) (print "FAILED: " name))))

(define (next seed) (remainder (* seed 16807) 2147483647))      ; Park and Miller, 1988
(define (pick seed n) (remainder (quotient seed 65536) n))
(define (compute n) (let loop ((i n) (l '())) (if (= i 0) (length l) (loop (- i 1) (cons i l)))))

(define mutexes (list->vector (map (lambda (i) (new-mutex)) (iota 4))))
(define counts (make-vector 4 0))       ; each changed only by who has the mutex
(define (count! i) (vector-set! counts i (+ 1 (vector-ref counts i))))
(define answers (new-channel 5))

;; -> how often it had mutex 0, 1, 2, 3
(define (work id)
  (let ((mine (make-vector 4 0)))
    (define (have! i) (count! i) (vector-set! mine i (+ 1 (vector-ref mine i))))
    (let loop ((n rounds) (seed (next (+ 77 id))))
      (if (> n 0)
          (let* ((i (pick seed 4)) (seed (next seed)))
            (case (pick seed 6)
              ((0) (with-mutex (vector-ref mutexes i) (have! i) (compute 200)))
              ((1) (with-mutex (vector-ref mutexes i)           ; always in this order: no deadlock
                     (have! i)
                     (if (< i 3) (with-mutex (vector-ref mutexes (+ i 1)) (have! (+ i 1)) (thread-yield)))))
              ((2) (if (mutex-lock! (vector-ref mutexes i) .0001) (begin (have! i) (mutex-unlock! (vector-ref mutexes i)))))
              ((3) (sleep .0001))
              ((4) (channel-send! answers 1))
              (else (compute 1000) (thread-yield)))
            (loop (- n 1) (next seed)))))
    mine))

(define (all-equal? x l) (or (null? l) (and (equal? x (car l)) (all-equal? x (cdr l)))))

(define (main)
  (let* ((me (current-thread))
         (base (lambda (id) (exact->inexact (remainder id 5))))
         (threads (map (lambda (id) (spawn (lambda () (%set-priority! (current-thread) (base id)) (work id)))) (iota workers)))
         (all (list->vector threads))
         (over? #f)
         (received 0)
         (receiver (spawn (lambda () (channel-for-each (lambda (x) (set! received (+ received x))) answers) received)))
         ;; It has the highest priority, so it sleeps in between, or nobody else would run on one processor.
         (changer (spawn (lambda ()
                           (%set-priority! (current-thread) 9.)
                           (let loop ((seed 5) (n 0))
                             (if (not over?)
                                 (begin
                                   (%set-priority! (vector-ref all (pick seed workers)) (exact->inexact (- (pick (next seed) 9) 2)))
                                   (sleep .0002)
                                   (loop (next (next seed)) (+ n 1)))
                                 n))))))
    (let ((results (map thread-join threads)))
      (set! over? #t)
      (thread-join changer)
      (channel-close! answers)
      (thread-join receiver)
      (for-each (lambda (i)
                  (check (list 'count i) (= (vector-ref counts i) (fold-left (lambda (n v) (+ n (vector-ref v i))) 0 results)))
                  (check (list 'free i) (not (mutex-state (vector-ref mutexes i)))))
                (iota 4))
      (for-each (lambda (t) (check (list 'rank t) (= (%rank-of t) (self-base (thread-more t))))) threads)
      (check 'rank-of-main (= (%rank-of me) 0.)))))

;; Strict, over all processors: the threads of priority 2 never wait for anything. So if at least as many of them as there are processors
;; have not ended, one is always ready when a thread of priority 1 runs, and it should not. All begin with 5, as their parent.
(define (strict)
  (let* ((cores (%core-count)) (n (+ cores 8)) (done (make-vector n #f)) (early 0) (saw 0))
    (define (left) (let loop ((i 0) (k 0)) (if (= i n) k (loop (+ i 1) (if (vector-ref done i) k (+ k 1))))))
    (%set-priority! (current-thread) 5.)
    (let* ((high (map (lambda (i) (spawn (lambda () (%set-priority! (current-thread) 2.) (compute 100000) (compute 100000) (vector-set! done i #t)))) (iota n)))
           (low (map (lambda (i) (spawn (lambda ()
                                          (%set-priority! (current-thread) 1.)
                                          (thread-yield)            ; from here on it counts
                                          (>= (left) cores))))
                     (iota 5))))
      (check 'strict (all-equal? #f (map thread-join low)))
      (for-each thread-join high))))

;; What is lent counts at once, also for a thread that is ready and does not come to run: one of priority 1 has a mutex, more threads of priority 2 than there
;; are processors compute, and then we want it, with priority 5. If that fails, this does not end.
(define (lent)
  (let* ((n (+ (%core-count) 1)) (started (make-vector n #f)) (m (new-mutex)) (has? #f) (wanted? #f) (over? #f))
    (define (all-started?) (let loop ((i 0)) (or (= i n) (and (vector-ref started i) (loop (+ i 1))))))
    (define (wait-until f) (if (not (f)) (begin (sleep .0005) (wait-until f))))
    (%set-priority! (current-thread) 5.)
    (let ((owner (spawn (lambda ()
                          (%set-priority! (current-thread) 1.)
                          (with-mutex m
                            (set! has? #t)
                            (let loop () (if (not wanted?) (begin (thread-yield) (loop)))))
                          (%rank-of (current-thread))))))
      (wait-until (lambda () has?))
      (let ((busy (map (lambda (i) (spawn (lambda ()
                                            (%set-priority! (current-thread) 2.)
                                            (vector-set! started i #t)
                                            (let loop () (if (not over?) (begin (compute 100) (loop)))))))
                       (iota n))))
        (wait-until all-started?)
        (sleep .003)                    ; by now the owner has most probably been stopped; if not, this is only a weaker test
        (set! wanted? #t)
        (with-mutex m (set! over? #t))
        (for-each thread-join busy)
        (check 'given-back (= (thread-join owner) 1.))))))

;; Those that were woken go before their equals, but not for ever. On each processor two threads wake each other up all the time, or one that was woken
;; computes; then another one with the same priority wants to run once. If it never does, this does not end.
(define (boosted work)
  (let* ((n (%core-count)) (over? #f) (started (make-vector n #f)))
    (define (all-started?) (let loop ((i 0)) (or (= i n) (and (vector-ref started i) (loop (+ i 1))))))
    (%set-priority! (current-thread) 5.)
    (let ((busy (map (lambda (i) (spawn (lambda ()
                                          (%set-priority! (current-thread) 1.)
                                          (sleep .0005)
                                          (vector-set! started i #t)
                                          (work (lambda () over?)))))
                     (iota n))))
      (let wait () (if (not (all-started?)) (begin (sleep .0005) (wait))))
      (thread-join (spawn (lambda () (%set-priority! (current-thread) 1.) (thread-yield) (set! over? #t))))
      (for-each thread-join busy))))
(define (computes over?) (if (not (over?)) (begin (compute 100) (computes over?))))
(define (answers-all-the-time over?)
  (let* ((ask (new-channel)) (answer (new-channel)) (server (spawn (lambda () (channel-for-each (lambda (x) (channel-send! answer x)) ask)))))
    (let loop () (if (not (over?)) (begin (channel-send! ask 1) (channel-receive! answer) (loop))))
    (channel-close! ask)
    (thread-join server)))

(main)
(strict)
(for-each (lambda (i) (boosted computes) (boosted answers-all-the-time)) (iota 3))
(for-each (lambda (i) (lent)) (iota 5))
(if (= failures 0) (print "priorities: done"))
(exit (if (= failures 0) 0 1))
