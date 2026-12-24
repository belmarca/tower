;;; interrupt.scm -- make a thread do something else, whatever it is doing.
;;;
;;; Of use for control-C in the REPL, to report a deadlock where the main thread is
;;; waiting, or to end a thread. The system provides (see runtime/c/scheduler.c):
;;;
;;;     (%poke t)            if t is running, it shall look at its pending field, soon
;;;     (%on-stack k f)      forget the current stack, call (f) on top of the stack k
;;;                          of a thread
;;;
;;; This file has a name of its own so that backtraces can leave out its frames.

;; Make thread t call (f) now, on top of whatever it is doing, even if it is
;; waiting. If f returns, t goes on, or waits, as before; if f leaves by an error or a
;; continuation, that is what t does. Returns #f if t has ended.
;;
;; If t is running, we ask it: it will look at its pending field soon. If it is
;; waiting, it is in some queue, and whoever finds it there will wake it. So it stays
;; there, `parked', while another thread calls (f) on its stack. If f returns, t gets
;; its stack back. If f does not, the other thread goes on in place of t for good, and
;; when t is woken, nothing happens.
;;
;; Beware that a mutex or a value may be on its way to a thread that left like this:
;; then it is lost.
(define-record parked
  thread        ; who uses the stack
  stack
  woken)        ; known to the runtime: #t if t can go on when it has its stack back, or
                ; instead the value that %suspend shall return; 'over if it goes on waiting
(define %parked:woken 3)

;; A thread that is busy with an output port shall finish that first. Its pending field
;; is then a list: %busy, or what to call afterwards, the last first, and %busy.
(define %busy '(busy))
(define (%not-busy! t)
  (let ((l (thread-pending t)))
    (if (%record-cas! t %thread:pending l #f)
        (let loop ((l l)) (if (not (eq? l %busy)) (begin (loop (cdr l)) ((car l)))))
        (%not-busy! t))))
;; Is t busy? Then it will call f.
(define (%when-not-busy! t f)
  (let ((l (thread-pending t)))
    (and (pair? l) (or (%record-cas! t %thread:pending l (cons f l)) (%when-not-busy! t f)))))

(define (thread-interrupt! t f)
  ;; The stack is used by us, for t, and f has returned. (From now on, whoever wants to
  ;; interrupt us will find that we have ended, and turn to t.) If t was woken
  ;; meanwhile, we are t from now on, and return to what it was doing. It must not have to
  ;; queue again: with an interruption every time before its turn, it would never run.
  (define (give-back! t p)
    (set-thread-waiting! (%thread) #t)
    (if (%record-cas! p %parked:woken #f 'over)
        (begin (set-thread-resume! t (parked-stack p)) (%schedule))
        (begin (%set-thread! t) (set-thread-resume! t #f) (parked-woken p))))
  (define (park! t stack)
    (let* ((other (make-thread #f #f '() #f #f (thread-name t) #f)) (p (make-parked other stack #f)))
      (set-thread-resume! other
        (lambda () (%on-stack stack (lambda () (f) (give-back! t p)))))
      (if (%record-cas! t %thread:resume stack p) (begin (%ready! other) #t) #f)))
  ;; It may not notice, since it stops running just now: then we take the request back.
  (define (ask! t)
    (define (wait)
      (cond ((not (eq? (thread-pending t) f)) #t)
            ((or (thread-resume t) (eq? (thread-waiting t) #t))
             (not (%record-cas! t %thread:pending f #f)))
            (else (%poke t) (thread-yield) (wait))))
    (if (%record-cas! t %thread:pending #f f) (wait) #f))
  (define (try-now x)                   ; x stands for t. Returns #f if we must try again.
    (let ((how (thread-resume x)))      ; first this, then:
      (cond ((eq? (thread-pending x) 'closed) #f)
            ((%when-not-busy! x f) #t)
            ((not how) (ask! x))
            ((parked? how) (try-now (parked-thread how)))
            ((or (procedure? how) (vector? how)) #f)        ; not started, or inside of a host callback: wait
            (else (park! x how)))))
  (cond ((eq? t (%thread)) (if (not (%when-not-busy! t f)) (f)) #t)
        ((eq? (thread-waiting t) #t) #f)
        ((try-now t) #t)
        (else (thread-yield) (thread-interrupt! t f))))

;; Raise c in thread t.
(define (thread-raise! t c) (thread-interrupt! t (lambda () (raise c))))

;; Called by a processor when all threads wait for each other: that is an error of the
;; main thread, where it is waiting. If its handler returns, it goes on waiting.
;; Returns #f if we cannot interrupt it.
(define (%report-deadlock)
  (define (in-callback? t)
    (let ((how (thread-resume t))) (if (parked? how) (in-callback? (parked-thread how)) (vector? how))))
  (and %main-thread
       (not (in-callback? %main-thread))
       (thread-interrupt! %main-thread
         (lambda ()
           (for-each (lambda (t) (if (not (eq? t %main-thread)) (%show-thread t stderr))) (named-threads))
           (%signal-trap 'deadlock #t #f)))))
