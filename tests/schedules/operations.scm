;; Every operation of lib/threads.scm and lib/interrupt.scm, by two or three threads, under
;; all schedules, or as many as allowed. Arguments: number of runs for each check
;; (default 3000), then parts of names, to run only these checks.
;;
;; A check returns what remains when all threads have ended, `expect' looks at it.

(define limit (if (pair? (command-line)) (string->number (car (command-line))) 3000))
(define wanted (if (pair? (command-line)) (cdr (command-line)) '()))
(define failures 0)

(define (check name thunk . options)
  (if (or (null? wanted) (any (lambda (w) (string-search name w)) wanted))
      (begin
        (write-string (string-append name ": "))
        (if (not (eq? #t (apply check-schedules thunk (append options (list 'limit limit 'seconds 600)))))
            (set! failures (+ failures 1))))))

(define (is value) (lambda (x) (equal? x value)))
(define (one-of . l) (lambda (x) (if (member x l) #t #f)))
(define (all . l) (map thread-join (map spawn l)))
(define (empty? c)                      ; nobody has left anything in the channel
  (let ((s (channel-state c)))
    (and (%queue-empty? (vector-ref s 0)) (= (vector-ref s 1) 0)
         (%queue-empty? (vector-ref s 2)) (%queue-empty? (vector-ref s 3)))))

;; ---- Threads, mutexes, waiting rooms

(check "join: before and after the end"
  (lambda () (let ((t (spawn (lambda () 1)))) (list (thread-join t) (thread-join t))))
  'expect (is '(1 1)))
(check "join: by two"
  (lambda () (let ((t (spawn (lambda () 1)))) (all (lambda () (thread-join t)) (lambda () (thread-join t)))))
  'expect (is '(1 1)))
(check "join: an error"
  (lambda () (let ((t (spawn (lambda () (try (lambda () (raise 'no)) (lambda (c) c)))))) (thread-join t)))
  'expect (is 'no))
(check "yield"
  (lambda () (all (lambda () (thread-yield) 1) (lambda () (thread-yield) 2)))
  'expect (is '(1 2)))
(check "names"
  (lambda ()
    (let ((l (list (spawn (lambda () 1) 'a) (spawn (lambda () 2) 'b)))) (map thread-join l) (map thread-name (named-threads))))
  'expect (one-of '(main) '(main a) '(main b) '(main a b)))

(define (count-with n)                  ; n threads
  (lambda ()
    (let* ((m (new-mutex)) (count 0) (work (lambda () (with-mutex m (set! count (+ count 1))))))
      (apply all (map (lambda (i) work) (iota n)))
      (list count (mutex-state m)))))
(check "mutex: 2 threads" (count-with 2) 'expect (is '(2 #f)))
(check "mutex: 3 threads" (count-with 3) 'expect (is '(3 #f)))

(check "waiting room: notify-one!"
  (lambda ()
    (let ((m (new-mutex)) (room (new-waiting-room)) (ready #f))
      (all (lambda () (with-mutex m (let loop () (if ready 1 (begin (wait-in! room m) (loop))))))
           (lambda () (with-mutex m (set! ready #t)) (notify-one! room) 2))))
  'expect (is '(1 2)))
(check "waiting room: notify-all!"
  (lambda ()
    (let* ((m (new-mutex)) (room (new-waiting-room)) (ready #f)
           (wait (lambda () (with-mutex m (let loop () (if ready 1 (begin (wait-in! room m) (loop))))))))
      (all wait wait (lambda () (with-mutex m (set! ready #t)) (notify-all! room) 2))))
  'expect (is '(1 1 2)))
(check "sleep"
  (lambda () (all (lambda () (sleep 1) 1) (lambda () (sleep 2) 2)))
  'expect (is '(1 2)))

;; ---- Channels

(for-each
 (lambda (capacity)
   (define (name s) (string-append "channel " (number->string capacity) ": " s))
   (check (name "order, and close")
     (lambda ()
       (let ((c (new-channel capacity)))
         (spawn (lambda () (channel-send! c 1) (channel-send! c 2) (channel-close! c)))
         (let* ((a (channel-receive! c)) (b (channel-receive! c)) (d (channel-receive! c))) (list a b (eof-object? d) c))))
     'expect (lambda (l) (and (equal? (list-head l 3) '(1 2 #t)) (empty? (cadddr l)))))
   (check (name "two senders")
     (lambda ()
       (let ((c (new-channel capacity)))
         (spawn (lambda () (channel-send! c 1)))
         (spawn (lambda () (channel-send! c 2)))
         (let* ((a (channel-receive! c)) (b (channel-receive! c))) (list (+ a b) c))))
     'expect (lambda (l) (and (= (car l) 3) (empty? (cadr l)))))
   (check (name "two receivers, then closed")
     (lambda ()
       (let* ((c (new-channel capacity)) (f (lambda () (let ((x (channel-receive! c))) (if (eof-object? x) 0 x))))
              (l (map spawn (list f f))))
         (channel-send! c 5)
         (channel-close! c)
         (sort (map thread-join l) <)))
     'expect (is '(0 5))))
 '(0 1))

;; ---- Select

(check "select: receive from either of two"
  (lambda ()
    (let ((a (new-channel)) (b (new-channel)))
      (spawn (lambda () (channel-send! a 1)))
      (spawn (lambda () (channel-send! b 2)))
      (let* ((f (lambda () (select ((receive x a) x) ((receive x b) x)))) (x (f)) (y (f))) (list (+ x y) a b))))
  'expect (lambda (l) (and (= (car l) 3) (empty? (cadr l)) (empty? (caddr l)))))
(check "select: send to either of two"
  (lambda ()
    (let* ((a (new-channel)) (b (new-channel)) (t (spawn (lambda () (select ((send a 1) 'a) ((send b 2) 'b))))))
      (let ((x (channel-receive! b))) (list x (thread-join t) a b))))
  'expect (lambda (l) (and (equal? (list-head l 2) '(2 b)) (empty? (caddr l)) (empty? (cadddr l)))))
(define (meet seconds)                  ; two selects, one of which sends; they may miss each other
  (lambda ()
    (let ((c (new-channel)))
      (let ((t (spawn (lambda () (select ((send c 1) 'sent) ((timeout seconds) 'late)))))
            (x (select ((receive x c) x) ((timeout seconds) 'late))))
        (list x (thread-join t) c)))))
(check "select: both sides, with timeouts" (meet 1)
  'expect (lambda (l) (and (member (list-head l 2) '((1 sent) (late late))) (empty? (caddr l)))))
(check "select: timeout"
  (lambda ()
    (let ((c (new-channel))) (list (select ((receive x c) x) ((timeout 1) 'late)) c)))
  'expect (lambda (l) (and (eq? (car l) 'late) (empty? (cadr l)))))
(check "select: timeout, or a value that comes late"
  (lambda ()
    (let* ((c (new-channel 1)) (t (spawn (lambda () (channel-send! c 1)))) (x (select ((receive x c) x) ((timeout 1) 'late))))
      (thread-join t)
      (if (eq? x 'late) (channel-receive! c) x)))
  'expect (is 1))
(check "select: one channel, both ways"
  (lambda ()
    (let* ((c (new-channel)) (f (lambda () (select ((send c 1) 'sent) ((receive x c) 'received))))) (append (sort (all f f) symbol<?) (list c))))
  'expect (lambda (l) (and (equal? (list-head l 2) '(received sent)) (empty? (caddr l)))))
(check "select: room in a channel"      ; the offer of a sender is admitted: 'again
  (lambda ()
    (let ((c (new-channel 1)))
      (channel-send! c 1)
      (let* ((t (spawn (lambda () (select ((send c 2) 'sent))))) (x (channel-receive! c)) (y (channel-receive! c))) (list x y (thread-join t) c))))
  'expect (lambda (l) (and (equal? (list-head l 3) '(1 2 sent)) (empty? (cadddr l)))))
(check "select: a channel that is closed"
  (lambda ()
    (let* ((c (new-channel)) (t (spawn (lambda () (select ((receive x c) (eof-object? x)))))))
      (channel-close! c)
      (thread-join t)))
  'expect (is #t))

;; ---- Interruptions

(define (interrupt-once victim . help)  ; victim: gets what helps it to end
  (lambda ()
    (let* ((c (new-channel)) (n 0) (t (spawn (lambda () (victim c)))))
      (let ((done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
        (if (pair? help) ((car help) c))
        (list (thread-join t) (if done? 1 0) n)))))
(define (once value) (one-of (list value 1 1) (list value 0 0)))
(check "interrupt: a receiver"
  (interrupt-once channel-receive! (lambda (c) (channel-send! c 5))) 'expect (once 5))
(check "interrupt: a sender"
  (interrupt-once (lambda (c) (channel-send! c 5) 5) channel-receive!) 'expect (once 5))
(check "interrupt: a thread that sleeps"
  (interrupt-once (lambda (c) (sleep 1) 5)) 'expect (once 5))
(check "interrupt: a thread that yields"
  (interrupt-once (lambda (c) (thread-yield) 5)) 'expect (once 5))
(check "interrupt: a thread that is not waiting"
  (interrupt-once (lambda (c) 5)) 'expect (once 5))
(check "interrupt: a thread that runs, with time slices"
  (interrupt-once (lambda (c) 5)) 'ticks 1 'expect (once 5))
(check "interrupt: suspending for nothing"      ; f of %suspend returns: rt_stay in scheduler.c
  (interrupt-once (lambda (c) (%suspend (lambda (me) 'again)))) 'expect (once 'again))
(check "interrupt: a select"
  (interrupt-once (lambda (c) (select ((receive x c) x))) (lambda (c) (channel-send! c 5))) 'expect (once 5))
(check "interrupt: while another thread wakes it"
  (lambda ()
    (let* ((c (new-channel)) (n 0) (t (spawn (lambda () (channel-receive! c)))) (s (spawn (lambda () (channel-send! c 5))))
           (done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
      (list (thread-join t) (if done? 1 0) n)))
  'expect (once 5))
(check "interrupt: by two"
  (lambda ()
    (let* ((c (new-channel)) (count (vector 0 0)) (t (spawn (lambda () (channel-receive! c))))
           (f (lambda (i) (lambda () (thread-interrupt! t (lambda () (vector-set! count i 1)))))))
      (let ((a (spawn (f 0))) (b (spawn (f 1))))
        (thread-join a) (thread-join b)
        (channel-send! c 5)
        (list (thread-join t) (vector->list count)))))
  'expect (is '(5 (1 1))))
(check "interrupt: each other"
  (lambda ()
    (let* ((me (current-thread)) (count (vector 0 0))
           (hit (lambda (t i) (if (thread-interrupt! t (lambda () (vector-set! count i 1))) 1 0)))
           (t (spawn (lambda () (hit me 0)))) (b (hit t 1)) (a (thread-join t)))
      (let loop () (if (< (vector-ref count 0) a) (begin (thread-yield) (loop))))       ; it comes soon, not at once
      (list (= a (vector-ref count 0)) (= b (vector-ref count 1)))))
  'expect (is '(#t #t)))
(check "interrupt: a thread in line for a mutex"
  (lambda ()
    (let* ((m (new-mutex)) (n 0))
      (mutex-lock! m)
      (let* ((t (spawn (lambda () (with-mutex m 5)))) (done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
        (mutex-unlock! m)
        (list (thread-join t) (if done? 1 0) n (mutex-state m)))))
  'expect (one-of '(5 1 1 #f) '(5 0 0 #f)))
(check "interrupt: a thread that joins another"
  (lambda ()
    (let* ((n 0) (a (spawn (lambda () 5))) (t (spawn (lambda () (thread-join a)))) (done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
      (list (thread-join t) (if done? 1 0) n)))
  'expect (once 5))
(check "interrupt: an interruption that waits"
  (lambda ()
    (let* ((c (new-channel 1)) (inner (new-channel 1)) (n (vector 0 0)) (t (spawn (lambda () (channel-receive! c)))))
      (thread-interrupt! t (lambda () (vector-set! n 0 (channel-receive! inner))))
      (thread-interrupt! t (lambda () (vector-set! n 1 2)))
      (channel-send! c 5)
      (channel-send! inner 1)
      (list (thread-join t) (vector->list n))))
  'expect (is '(5 (1 2))))
;; The value is in the slot of t when the interruption uses the slot too.
(check "interrupt: a value that was just given"
  (lambda ()
    (let* ((c (new-channel 0)) (inner (new-channel 1)) (t (spawn (lambda () (channel-receive! c)))))
      (channel-send! inner 1)
      (channel-send! c 5)
      (thread-interrupt! t (lambda () (channel-receive! inner)))
      (thread-join t)))
  'expect (is 5))
;; t gets the mutex without waiting, or not; then it never waits again.
(check "interrupt: a thread that need not wait after all"
  (lambda ()
    (let* ((m (new-mutex)) (noticed #f))
      (mutex-lock! m)
      (let ((t (spawn (lambda ()
                        (mutex-lock! m)
                        (let loop () (if (not noticed) (begin (%step 10 #f 0 #f) (loop))))  ; 10: wait in a loop, see explore.scm
                        3))))
        (thread-interrupt! t (lambda () (set! noticed #t)))
        (mutex-unlock! m)
        (thread-join t))))
  'expect (is 3))
;; The value of t, or the error that ended it: it may come at any time, even before a `try'.
(define (end-of t) (try (lambda () (thread-join t)) (lambda (c) c)))
;; An interrupter writes `pending', then looks at the queue; one who waits enters the queue, then
;; looks at `pending'. If they could miss each other, t would wait forever.
(define (check-ended name wait)         ; (wait) never returns
  (check (string-append "raise: ends a wait for " name)
    (lambda ()
      (let ((t (spawn wait)))
        (thread-raise! t 'enough)
        (end-of t)))
    'errors #t 'expect (is 'enough)))
(check-ended "a value" (lambda () (channel-receive! (new-channel))))
(check-ended "a receiver" (lambda () (channel-send! (new-channel) 1)))
(check-ended "one of two channels" (lambda () (select ((receive x (new-channel)) x) ((send (new-channel) 1) 2))))
(check-ended "a mutex" (lambda () (let ((m (new-mutex))) (mutex-lock! m) (mutex-lock! m))))
(check-ended "a notification"
             (lambda () (let ((m (new-mutex)) (room (new-waiting-room))) (with-mutex m (let loop () (wait-in! room m) (loop))))))
(check-ended "a thread" (lambda () (thread-join (current-thread))))
(check "raise: ends a sleep"
  (lambda ()
    (let ((t (spawn (lambda () (sleep 1) (sleep 1) 'late))))
      (thread-raise! t 'enough)
      (end-of t)))
  'errors #t 'expect (one-of 'enough 'late))
;; When t has been woken, it may wait for something else before the processor on which it
;; waited first has looked at `pending'.
(check "interrupt: between two waits"
  (lambda ()
    (let* ((a (new-channel 0)) (b (new-channel 0)) (n 0)
           (t (spawn (lambda () (let* ((x (channel-receive! a)) (y (channel-receive! b))) (list x y))))))
      (channel-send! a 1)
      (let ((done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
        (channel-send! b 2)
        (list (thread-join t) (if done? 1 0) n))))
  'expect (is '((1 2) 1 1)))
(check "interrupt: between a wait for a mutex and one for a thread"
  (lambda ()
    (let* ((m (new-mutex)) (n 0) (other (spawn (lambda () 7))))
      (mutex-lock! m)
      (let* ((t (spawn (lambda () (with-mutex m 1) (thread-join other)))) (u (spawn (lambda () (thread-interrupt! t (lambda () (set! n (+ n 1))))))))
        (mutex-unlock! m)
        (list (thread-join t) (= n (if (thread-join u) 1 0)) (mutex-state m)))))
  'expect (is '(7 #t #f)))
;; An error may come anywhere in with-mutex: afterwards, the mutex is free.
(check "raise: around with-mutex"
  (lambda ()
    (let* ((m (new-mutex)) (t (spawn (lambda () (with-mutex m 1)))))
      (thread-raise! t 'enough)
      (list (end-of t) (mutex-state m))))
  'errors #t 'expect (one-of '(1 #f) '(enough #f)))
(check "raise: a thread that gets the mutex just now"
  (lambda ()
    (let ((m (new-mutex)))
      (mutex-lock! m)
      (let ((t (spawn (lambda () (with-mutex m 1)))))
        (let ((u (spawn (lambda () (thread-raise! t 'enough)))))
          (mutex-unlock! m)
          (thread-join u)
          (list (end-of t) (mutex-state m))))))
  'errors #t 'expect (one-of '(1 #f) '(enough #f)))
(check "raise: the first of two in line for a mutex"
  (lambda ()
    (let ((m (new-mutex)))
      (mutex-lock! m)
      (let* ((t (spawn (lambda () (with-mutex m 1)))) (v (spawn (lambda () (with-mutex m 2)))))
        (thread-raise! t 'enough)
        (mutex-unlock! m)
        (list (end-of t) (thread-join v) (mutex-state m)))))
  'errors #t 'expect (one-of '(1 2 #f) '(enough 2 #f)))
(check "raise: inside of wait-in!"
  (lambda ()
    (let* ((m (new-mutex)) (room (new-waiting-room)) (ready #f)
           (t (spawn (lambda () (with-mutex m (let loop () (if (not ready) (begin (wait-in! room m) (loop)))) 1)))))
      (thread-raise! t 'enough)
      (with-mutex m (set! ready #t) (notify-one! room))
      (list (end-of t) (mutex-state m))))
  'errors #t 'expect (one-of '(1 #f) '(enough #f)))
;; The second error comes while the first is being handled.
(check "raise: two errors around with-mutex"
  (lambda ()
    (let* ((m (new-mutex)) (t (spawn (lambda () (with-mutex m 1)))))
      (thread-raise! t 'enough)
      (thread-raise! t 'enough)
      (list (end-of t) (mutex-state m))))
  'errors #t 'expect (one-of '(1 #f) '(enough #f)))
;; The error ends a sender that has taken the receiver out of the queue already. (That was found
;; after 1091 runs.)
(check "raise: a sender that hands over a value"
  (lambda ()
    (let* ((c (new-channel 1)) (r (spawn (lambda () (channel-receive! c)))) (t (spawn (lambda () (channel-send! c 1)))))
      (thread-raise! t 'enough)
      (channel-send! c 2)               ; whatever happened to 1, the receiver gets a value
      (thread-join r)))
  'limit (max limit 3000) 'errors #t 'expect (one-of 1 2))
;; The handler of a signal raises an error, in any thread but the main one. Those who are left can go on.
;; Not in a new thread, before it has handlers: ours go through `thread-interrupt!', which waits for that.
(define (interrupted)
  (if (not (or (eq? (current-thread) %main-thread) (eq? (thread-pending (current-thread)) 'closed))) (raise 'signal)))
(check "signal: around a mutex"
  (lambda ()
    (let* ((m (new-mutex)) (t (spawn (lambda () (with-mutex m 1)))) (u (spawn (lambda () (with-mutex m 1)))))
      (let* ((x (end-of t)) (y (end-of u))) (list x y (mutex-state m)))))
  'errors #t 'signal interrupted 'expect (one-of '(1 1 #f) '(1 signal #f) '(signal 1 #f)))
(check "signal: around a channel"
  (lambda ()
    (let* ((c (new-channel 1)) (r (spawn (lambda () (channel-receive! c)))) (t (spawn (lambda () (channel-send! c 1)))))
      (end-of t)
      (if (eq? (end-of (spawn (lambda () (select ((send c 1) 'sent) (else 'full))))) 'signal) 'signal (end-of r))))
  'errors #t 'signal interrupted 'expect (one-of 1 'signal))
(check "raise: ends a thread that waits"
  (lambda ()
    (let ((t (spawn (lambda () (try (lambda () (channel-receive! (new-channel))) (lambda (c) c))))))
      (list (thread-raise! t 'enough) (try (lambda () (thread-join t)) (lambda (c) c)))))
  ;; Too early, before its handler is there: that is an error of the thread, like any other.
  'errors #t 'expect (is '(#t enough)))

;; ---- Time limits: whatever comes first, both sides agree about it, and nobody stays in a queue.

(define (idle? . l) (every (lambda (x) (if (mutex? x) (not (mutex-state x)) (empty? x))) l))
(check "limit: a mutex that is never free"
  (lambda ()
    (let ((m (new-mutex)))
      (mutex-lock! m)
      (let ((got? (thread-join (spawn (lambda () (mutex-lock! m 1)))))) (list got? (eq? (mutex-state m) (current-thread))))))
  'expect (is '(#f #t)))
(check "limit: a mutex that becomes free"
  (lambda ()
    (let ((m (new-mutex)))
      (mutex-lock! m)
      (let ((t (spawn (lambda () (if (mutex-lock! m 1) (begin (mutex-unlock! m) 'got) 'late)))))
        (mutex-unlock! m)
        (list (thread-join t) (mutex-state m)))))
  'expect (one-of '(got #f) '(late #f)))
(check "limit: the first of two in line for a mutex"
  (lambda ()
    (let ((m (new-mutex)))
      (mutex-lock! m)
      (let* ((t (spawn (lambda () (if (mutex-lock! m 1) (begin (mutex-unlock! m) 'got) 'late)))) (u (spawn (lambda () (with-mutex m 2)))))
        (mutex-unlock! m)
        (list (thread-join t) (thread-join u) (mutex-state m)))))
  'expect (one-of '(got 2 #f) '(late 2 #f)))
(check "limit: receive, or a value that comes late"
  (lambda ()
    (let* ((c (new-channel 1)) (t (spawn (lambda () (channel-send! c 1)))) (x (channel-receive! c 1 'late)))
      (thread-join t)
      (list (if (eq? x 'late) (channel-receive! c) x) c)))
  'expect (lambda (l) (and (eqv? (car l) 1) (empty? (cadr l)))))
(check "limit: both sides of a channel"
  (lambda ()
    (let* ((c (new-channel)) (t (spawn (lambda () (channel-send! c 1 1)))) (x (channel-receive! c 1 'late)))
      (list x (thread-join t) c)))
  'expect (lambda (l) (and (member (list-head l 2) '((1 #t) (late #f))) (empty? (caddr l)))))
(check "limit: a thread that ends"
  (lambda ()
    (let* ((c (new-channel 1)) (t (spawn (lambda () (channel-receive! c)))) (x (thread-join t 1 'late)))
      (channel-send! c 5)
      (list x (thread-join t))))
  'expect (is '(late 5)))
(check "limit: a thread that ends, perhaps in time"
  (lambda () (let ((t (spawn (lambda () (sleep 1) 5)))) (list (thread-join t 1 'late) (thread-join t))))
  'expect (one-of '(late 5) '(5 5)))
(check "limit: a notification that never comes"
  (lambda ()
    (let* ((m (new-mutex)) (room (new-waiting-room)) (x (with-mutex m (wait-in! room m 1))))
      (list x (mutex-state m) (%queue-empty? (waiting-room-queue room)))))
  'expect (is '(#f #f #t)))
(check "limit: a notification, or not in time"  ; if we were told, it is so
  (lambda ()
    (let* ((m (new-mutex)) (room (new-waiting-room)) (ready #f) (t (spawn (lambda () (with-mutex m (set! ready #t) (notify-one! room)))))
           (x (with-mutex m (let loop () (cond (ready 'ready) ((wait-in! room m 1) (loop)) (else (if ready 'ready 'late)))))))
      (thread-join t)
      (list x (mutex-state m) (%queue-empty? (waiting-room-queue room)))))
  'expect (one-of '(ready #f #t) '(late #f #t)))
(check "limit: an old timer does not end another wait"
  (lambda ()
    (let* ((a (new-channel 1)) (b (new-channel)) (s (spawn (lambda () (channel-send! a 1) (sleep 2) (channel-send! b 2))))
           (x (channel-receive! a 1 'late)) (y (channel-receive! b)))
      (list y (memv x '(1 late)))))
  'expect (lambda (l) (and (eqv? (car l) 2) (pair? (cadr l)))))
(check "limit: 0, and nothing is there"
  (lambda ()
    (let ((m (new-mutex)) (c (new-channel)))
      (mutex-lock! m)
      (list (mutex-lock! m 0) (channel-receive! c 0 'none) (channel-send! c 1 0) (thread-join (current-thread) 0 'runs) (empty? c))))
  'expect (is '(#f none #f runs #t)))
(check "limit: an interruption meanwhile" ; it takes no time away, and does not make it wait for ever
  (lambda ()
    (let* ((c (new-channel 1)) (n 0) (t (spawn (lambda () (channel-receive! c 1 'late)))) (done? (thread-interrupt! t (lambda () (set! n (+ n 1))))))
      (channel-send! c 5)
      (list (thread-join t) (= n (if done? 1 0)))))
  'expect (one-of '(5 #t) '(late #t)))
(check "limit: an error ends it"
  (lambda ()
    (let* ((c (new-channel)) (t (spawn (lambda () (channel-receive! c 1 'late)))))
      (thread-raise! t 'enough)
      (list (end-of t) (empty? c))))
  'errors #t 'expect (one-of '(enough #t) '(late #t)))

;; ---- What (srfi 18) needs: a mutex locked for a thread that ends is free afterwards, whoever comes first.

(check "abandon: a mutex locked for a thread that ends"
  (lambda ()
    (let* ((m (new-mutex)) (t (spawn (lambda () 5))))
      (%own! t m)
      (if (and (%record-word-cas! m 1 #f t) (not (%own! t m))) (%abandon! t m))
      (thread-join t)
      (%abandon-all! t)
      (list (mutex-state m) (self-owned (thread-more t)))))
  'expect (one-of '(abandoned #t) '(abandoned ())))       ; (): t had ended before it had such a list
(check "abandon: one waits for the mutex"
  (lambda ()
    (let* ((m (new-mutex))
           (t (spawn (lambda () (let ((me (current-thread))) (%own! me m) (if (%record-word-cas! m 1 #f me) 'mine 'not)))))
           (u (spawn (lambda () (let ((got? (%wait m (lambda (me) (%enter-mutex! m me))))) (if got? (thread-slot (current-thread)) 'free))))))
      (list (thread-join t) (thread-join u))))
  'expect (one-of '(mine abandoned) '(mine free)))

;; ---- Priorities: what an owner of a mutex has got from those who wait does not stay when they do not wait any more. From here on,
;; all threads have a rank.

(define (ranks . l) (map %rank-of l))
(define (lent f)                        ; (f mutex): somebody of priority 5 wants it, for as long as it likes, and we have it
  (lambda ()
    (let* ((m (new-mutex)) (me (current-thread)))
      (%set-priority! me 1.)
      (mutex-lock! m)
      (let ((t (spawn (lambda () (%set-priority! (current-thread) 5.) (f m)))))
        (mutex-unlock! m)
        (let ((x (thread-join t))) (list x (mutex-state m) (ranks me t)))))))
(check "priority: lent by one who gets the mutex" (lent (lambda (m) (with-mutex m 1))) 'expect (is '(1 #f (1. 5.))))
(check "priority: lent by one who gives up" (lent (lambda (m) (if (mutex-lock! m 1) (mutex-unlock! m)) 1)) 'expect (is '(1 #f (1. 5.))))
(check "priority: it changes while they wait"
  (lambda ()
    (let* ((m (new-mutex)) (me (current-thread)))
      (%set-priority! me 1.)
      (mutex-lock! m)
      (let* ((t (spawn (lambda () (with-mutex m 1)))) (u (spawn (lambda () (%set-priority! t 7.)))))
        (mutex-unlock! m)
        (thread-join u)
        (list (thread-join t) (ranks me t)))))
  'expect (is '(1 (1. 7.))))
(check "priority: through two mutexes"
  (lambda ()
    (let* ((a (new-mutex)) (b (new-mutex)) (me (current-thread)))
      (%set-priority! me 1.)
      (mutex-lock! a)
      (let* ((t (spawn (lambda () (with-mutex b (with-mutex a 1))))) (u (spawn (lambda () (%set-priority! (current-thread) 5.) (with-mutex b 2)))))
        (mutex-unlock! a)
        (list (thread-join t) (thread-join u) (ranks me t u) (mutex-state a) (mutex-state b)))))
  'expect (is '(1 2 (1. 1. 5.) #f #f)))

(print (if (= failures 0) "schedules: all good" "schedules: FAILURES"))
(exit (if (= failures 0) 0 1))
