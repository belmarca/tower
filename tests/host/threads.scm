;;; threads.scm -- host calls by many threads at once, some of which block.

(include "../lib/check.scm")

(host-declare (c "#include <errno.h>" "#include <fcntl.h>" "#include <stdatomic.h>" "#include <string.h>" "#include <sys/timerfd.h>" "#include <time.h>" "#include <unistd.h>"))

(define (churn n) (if (> n 0) (begin (make-string 1000 n) (churn (- n 1)))))
(define (times n f) (if (> n 0) (begin (f n) (times (- n 1) f))))

;;; ---------------------------------------------------------------- Blocking while others collect

(define-host (make-pipe) (list (from int) (to int)) (c "int p[2]; if (pipe(p)) abort(); *from = p[0]; *to = p[1];"))
(define-host (read-some (fd int) (to buffer)) ssize blocking (c "read"))
(define-host (write-all (fd int) (from bytes)) ssize blocking (c "write"))
(define-host (close-it (fd int)) int (c "close"))
(define-host (slow-copy (s string) (microseconds int)) (owned string) blocking (c "usleep(microseconds); return strdup(s);"))
(define-host (slow-fill! (small buffer) (large buffer) (x char)) void blocking
  (c "usleep(2000); memset(small, x, small_length); memset(large, x, large_length);"))

;; A single processor that waits stops the whole program, so the other end
;; of a pipe must already have written what we read.
(define (through-pipe i)
  (let* ((p (make-pipe)) (text (string-append "message number " (number->string i))) (b (make-string 100 0)))
    (write-all (cadr p) text)
    (churn 20)
    (let ((n (read-some (car p) b)))
      (close-it (car p)) (close-it (cadr p))
      (string=? (substring b 0 n) text))))

(define stop #f)
(define garbage (map (lambda (i) (spawn (lambda () (let loop () (if (not stop) (begin (churn 100) (thread-yield) (loop))))))) (iota 3)))

(check (every (lambda (x) x) (parallel-map through-pipe (iota 300))) #t)
(check (parallel-map (lambda (i) (slow-copy (string-append "text " (number->string i)) (* 10 i))) (iota 50))
       (map (lambda (i) (string-append "text " (number->string i))) (iota 50)))
(check (every (lambda (x) x)
              (parallel-map (lambda (i)
                              (let ((a (make-string 24 0)) (b (make-string 300000 0)) (c (integer->char (+ 65 i))))
                                (slow-fill! a b c)
                                (and (= (byte-ref a 23) (+ 65 i)) (= (byte-ref b 299999) (+ 65 i)))))
                            (iota 20)))
       #t)

;;; ---------------------------------------------------------------- Direct calls, values released by the collector

(host-declare (c "static atomic_int live;" "static void drop(int *p) { atomic_fetch_sub(&live, 1); free(p); }"))
(define-host-type box (c "int *") (release (c "drop")))
(define-host (new-box (n int)) box (c "int *p = malloc(sizeof *p); *p = n; atomic_fetch_add(&live, 1); return p;"))
(define-host (unbox (b box)) int (c "*b"))
(define-host (live) int (c "atomic_load(&live)"))
(define (boxes k)
  (let loop ((i 0) (kept '()))
    (if (< i 2000)
        (loop (+ i 1) (let ((b (new-box i))) (cond ((= 0 (remainder i 100)) (cons b kept)) ((= 1 (remainder i 3)) (host-release! b) kept) (else kept))))
        (map unbox kept))))
(check (every (lambda (l) (equal? l (reverse (map (lambda (i) (* i 100)) (iota 20))))) (parallel-map boxes (iota 20))) #t)
(let loop ((n 0)) (if (and (> (live) 50) (< n 2000)) (begin (times 50 (lambda (i) (make-vector 10000 0))) (loop (+ n 1)))))
(check (<= (live) 50) #t)

;; The same value released by two threads: only one does it.
(define (race) (let ((b (new-box 1))) (thread-join (spawn (lambda () (host-release! b)))) (host-release! b) (host-released? b)))
(check (parallel-map (lambda (i) (race)) (iota 100)) (map (lambda (i) #t) (iota 100)))

(set! stop #t)
(for-each thread-join garbage)

;; All threads waiting inside of callbacks, for one that is not.
(define-host (call (f (function () int))) int (c "f()"))
(define gate (new-channel))
(define waiting (map (lambda (i) (spawn (lambda () (call (lambda () (channel-receive! gate)))))) (iota 100)))
(for-each (lambda (i) (channel-send! gate i)) (iota 100))
(check (fold-left + 0 (map thread-join waiting)) 4950)

;; The same, waiting for pipes: often another processor finds out which are ready.
(define-host (write-later (fd int) (from bytes)) int blocking (c "usleep(500); return write(fd, from, from_length);"))
(define (read-in-callback i)
  (let* ((p (make-pipe)) (text (number->string i)) (b (make-string 100 0)) (n 0))
    (spawn (lambda () (churn 30) (thread-yield) (write-later (cadr p) text)))
    (call (lambda ()
            (wait-for-input (car p))
            (churn 10)
            (set! n (read-some (car p) b))
            0))
    (close-it (car p)) (close-it (cadr p))
    (string=? (substring b 0 n) text)))
(check (every (lambda (x) x) (parallel-map read-in-callback (iota 100))) #t)

;; Closing a descriptor wakes up the thread that waits for it, also if it had just begun.
(define-host (make-pipe*) (list (from int) (to int))
  (c "int p[2]; if (pipe2(p, O_NONBLOCK)) abort(); *from = p[0]; *to = p[1];"))
(define-host (would-wait? (fd int)) bool (c "char c; return read(fd, &c, 1) < 0 && errno == EAGAIN;"))
(define (close-while-waiting i)
  (let* ((p (make-pipe*))
         (t (spawn (lambda () (let loop () (if (would-wait? (car p)) (begin (wait-for-input (car p)) (loop))))))))
    (times (* 37 (remainder i 100)) (lambda (i) (thread-yield)))
    (%close (car p))
    (thread-join t)
    (%close (cadr p))))
(times 1000 close-while-waiting)
;; Many at once: then a number that has just been closed belongs at once to another pipe, and somebody may begin to wait for it before
;; the one who closes is done. As all of them are closed in the end, everybody must wake up.
(times 20 (lambda (i) (parallel-map close-while-waiting (iota 100))))

;; Threads that are nearly always in blocking calls let the others run too.
(define-host (nap (us int)) int blocking (c "usleep"))
(define napping #t)
(define nappers
  (map (lambda (i) (spawn (lambda () (let loop () (if napping (begin (nap 1000) (loop)))))))
       (iota (* 2 (%core-count)))))
(sleep .05)
(set! napping #f)
(check (length (map thread-join nappers)) (* 2 (%core-count)))

;; Interrupted during such a call, a thread notices when the call is over, although it never waits
;; after that.
(let* ((inside #f) (noticed #f)
       (t (spawn (lambda ()
            (set! inside #t)
            (nap 100000)
            (let ((end (+ (%clock) 5000000000)))
              (let loop () (cond (noticed #t) ((> (%clock) end) #f) (else (loop)))))))))
  (let wait () (if (not inside) (begin (thread-yield) (wait))))
  (sleep .02)
  (thread-interrupt! t (lambda () (set! noticed #t)))
  (check (thread-join t) #t))

;; Threads that compute all the time leave some to those that wait for files: with
;; as many of them as this, 50 waits once took 64 time slices each, over 16 seconds.
(define-host (make-timer) int
  (c "int fd = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC);"
     "struct itimerspec ms = { { 0, 1000000 }, { 0, 1000000 } };"
     "timerfd_settime(fd, 0, &ms, NULL);"
     "return fd;"))
(define computing #t)
(define computers
  (map (lambda (i) (spawn (lambda () (let loop () (if computing (loop)))))) (iota (* 2 (%core-count)))))
(define start (%clock))
(let ((fd (make-timer)) (b (make-string 8 0)))
  (times 50 (lambda (i) (wait-for-input fd) (read-some fd b)))
  (close-it fd))
(check (< (- (%clock) start) 8000000000) #t)
(set! computing #f)
(for-each thread-join computers)

;; Waiting for a limited time.
(define (milliseconds thunk) (let ((start (%clock))) (thunk) (quotient (- (%clock) start) 1000000)))
(let* ((p (make-pipe*)) (b (make-string 8 0)))
  (check (wait-for-input (car p) .02) #f)
  (check (wait-for-input (car p) 0) #f)
  (check (wait-for-input (car p) -1) #f)
  (check (>= (milliseconds (lambda () (wait-for-input (car p) .05))) 50) #t)
  (check (wait-for-output (cadr p) .02) #t)
  (spawn (lambda () (sleep .02) (write-all (cadr p) "x")))
  (check (< (milliseconds (lambda () (check (wait-for-input (car p) 60) #t))) 30000) #t)
  (check (read-some (car p) b) 1)
  ;; Two wait for the same, one of them not for long.
  (let ((t (spawn (lambda () (wait-for-input (car p) 60)))) (u (spawn (lambda () (wait-for-input (car p) .01)))))
    (check (thread-join u) #f)
    (write-all (cadr p) "x")
    (check (thread-join t) #t))
  (close-it (car p)) (close-it (cadr p)))
;; It comes in time for many, but nobody has time to look: the processors are held until it is too late. If all was written before
;; the time of the first was over, nobody may be told that nothing came. (Many files, as the system names 64 at a time.)
(host-declare (c "static int many[300][2];"))
(define-host (open-many) void (c "for (int i = 0; i < 300; i++) if (pipe2(many[i], O_NONBLOCK)) abort();"))
(define-host (one-of-many (i int)) int (c "many[i][0]"))
(define-host (close-many) void (c "for (int i = 0; i < 300; i++) close(many[i][0]), close(many[i][1]);"))
(define-host (hold (us int)) int (c "usleep"))
(define-host (write-and-hold (us int)) int64
  (c "struct timespec t;" "for (int i = 0; i < 300; i++) if (write(many[i][1], \"x\", 1) != 1) abort();"
     "clock_gettime(CLOCK_MONOTONIC, &t);" "usleep(us);" "return t.tv_sec * 1000000000 + t.tv_nsec;"))
(open-many)
(let* ((start (%clock)) (waiting (map (lambda (i) (spawn (lambda () (wait-for-input (one-of-many i) .3)))) (iota 300))))
  (sleep .05)
  (let* ((holding (map (lambda (i) (spawn (lambda () (hold 500000)))) (iota (- (%core-count) 1))))
         (written (write-and-hold 500000))
         (answers (map thread-join waiting)))
    (check (or (every (lambda (x) x) answers) (> written (+ start 300000000))) #t)
    (for-each thread-join holding)))
(close-many)
;; What we wait for comes at about the time when we give up. Every byte must arrive,
;; and nobody be woken twice.
(define (close-call i)
  (let* ((p (make-pipe*)) (b (make-string 8 0))
         (t (spawn (lambda ()
                     (let loop ((k 0) (late 0))
                       (cond ((= k 100) late)
                             ((wait-for-input (car p) .001) (loop (+ k (max 0 (read-some (car p) b))) late))      ; perhaps woken in vain
                             (else (loop k (+ late 1)))))))))
    (times 100 (lambda (k) (sleep .001) (write-all (cadr p) "x")))
    (let ((late (thread-join t))) (close-it (car p)) (close-it (cadr p)) (>= late 0))))
(check (every (lambda (x) x) (parallel-map close-call (iota 50))) #t)

;; Interrupted, they wait again, but not for longer; and one who is told to stop, stops.
(let* ((p (make-pipe*)) (b (make-string 8 0)) (calls 0)
       (wait (lambda (seconds) (spawn (lambda () (try (lambda () (wait-for-input (car p) seconds)) (lambda (c) c))))))
       (t (wait .1)) (start (%clock)))
  (let loop () (if (thread-interrupt! t (lambda () (set! calls (+ calls 1)))) (begin (sleep .001) (loop))))
  (check (thread-join t) #f)
  (check (and (> calls 0) (< (- (%clock) start) 30000000000)) #t)
  (let ((t (wait 1000)))
    (sleep .01)
    (thread-raise! t 'enough)
    (check (thread-join t) 'enough)
    ;; nothing is left of it, or this would not be a deadlock
    (check (try (lambda () (channel-receive! (new-channel))) condition-kind) 'deadlock))
  ;; Who interrupts a thread may be slow, and believe that it still sleeps.
  (let ((t (wait 1000)))
    (sleep .01)
    (check (%cancel-sleep t) #t)
    (check (%cancel-wait-for-fd (car p) t) #f)
    (set-thread-waits-for! t 'again)
    (%ready! t)
    (sleep .01)
    (write-all (cadr p) "x")
    (check (thread-join t) #t))
  (close-it (car p)) (close-it (cadr p)))
;; Sleeping and waiting in turns, and interrupted all the time: every byte arrives.
(define (disturbed i)
  (let* ((p (make-pipe*)) (b (make-string 1 0))
         (t (spawn (lambda ()
                     (let loop ((k 0))
                       (if (< k 100)
                           (begin (sleep .0001)
                                  (loop (if (wait-for-input (car p) .0005) (+ k (max 0 (read-some (car p) b))) k)))
                           k)))))
         (u (spawn (lambda () (let loop () (if (thread-interrupt! t (lambda () #f)) (begin (thread-yield) (loop))))))))
    (times 100 (lambda (k) (if (= 0 (remainder k 4)) (sleep .0005)) (write-all (cadr p) "x")))
    (let ((k (thread-join t))) (thread-join u) (close-it (car p)) (close-it (cadr p)) k)))
(check (parallel-map disturbed (iota 20)) (map (lambda (i) 100) (iota 20)))

(finish)
