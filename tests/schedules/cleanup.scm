;; A thread that others end by thread-raise! does its clean-up first, whatever comes and when. As in
;; operations.scm. The first argument is the number of runs for each check.
;;
;; dynamic-wind is that of R7RS programs: they cannot be explored, but what it is made of can.
(define (utf8->text s) s)               ; for error messages, not used here
(define (%write-datum x port quoted?) (write x port))
(include "../../lib/r7rs/control.scm")

(define limit (if (pair? (command-line)) (string->number (car (command-line))) 3000))
(define wanted (if (pair? (command-line)) (cdr (command-line)) '()))
(define failures 0)
(define (check name thunk . options)
  (if (or (null? wanted) (any (lambda (w) (string-search name w)) wanted))
      (begin
        (write-string (string-append name ": "))
        (if (not (eq? #t (apply check-schedules thunk (append options (list 'limit limit 'seconds 600)))))
            (set! failures (+ failures 1))))))

(define (end-of t) (try (lambda () (thread-join t)) (lambda (c) c)))
;; t gets two errors. What becomes of it; then somebody must be able to lock m, or this is a deadlock.
(define (ended-twice m t)
  (let ((a (spawn (lambda () (thread-raise! t 'a)))))
    (thread-raise! t 'b)
    (let ((x (end-of t))) (mutex-lock! m) (mutex-unlock! m) (thread-join a) x)))
(define (one-of . l) (lambda (x) (if (member x l) #t #f)))

(check "with-mutex"
  (lambda () (let ((m (new-mutex))) (ended-twice m (spawn (lambda () (with-mutex m 1))))))
  'errors #t 'expect (one-of 1 'a 'b))
(check "wait-in!: it has the mutex again"
  (lambda ()
    (let* ((m (new-mutex)) (room (new-waiting-room)) (without 0)
           (t (spawn (lambda ()
                       (with-mutex m
                         (try (lambda () (wait-in! room m)) (lambda (c) (if (not (%mine? m)) (set! without (+ without 1))) (raise c))))))))
      (list (ended-twice m t) without)))
  'errors #t 'expect (one-of '(a 0) '(b 0)))
;; The clean-up is begun and done as often as the body is begun: once, or not at all.
(define (counted start form)            ; (start thunk): a thread; (form thunk clean-up)
  (lambda ()
    (let* ((body 0) (begun 0) (done 0)
           (x (ended-twice (new-mutex)
                (start (lambda ()
                         (form (lambda () (set! body 1) 1)
                               (lambda () (set! begun (+ begun 1)) (set! done (+ done 1)))))))))
      (list x (and (= begun done) (<= body done 1))))))
(define all-done (one-of '(1 #t) '(a #t) '(b #t)))
(check "with-cleanup" (counted spawn with-cleanup) 'errors #t 'expect all-done)
(define (r7:start thunk) (%spawn thunk '() (lambda () (%rewind! (%winds) '())) %report-thread-error))        ; as %r7-spawn
(check "dynamic-wind"
  (counted r7:start (lambda (thunk after) (r7:dynamic-wind (lambda () #f) thunk after)))
  'errors #t 'expect all-done)
;; As one is used to: what `before' has begun, `after' ends.
(check "dynamic-wind: it locks and unlocks a mutex"
  (lambda ()
    (let ((m (new-mutex)))
      (ended-twice m (r7:start (lambda () (r7:dynamic-wind (lambda () (mutex-lock! m)) (lambda () 1) (lambda () (mutex-unlock! m))))))))
  'errors #t 'expect (one-of 1 'a 'b))
(print (if (= failures 0) "clean-up: all good" "clean-up: FAILURES"))
(exit (if (= failures 0) 0 1))
