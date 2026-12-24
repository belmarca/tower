;;; interrupt.scm -- make a thread do something else, whatever it is doing.
;;;
;;; Of use for control-C in the REPL, to report a deadlock where the main thread is
;;; waiting, or to end a thread. The system provides (see runtime/c/):
;;;
;;;     (%poke t)            if t is running, it shall look at its pending field, soon
;;;     (%cancel-sleep t)    take t out of those that sleep; #f if it was not there
;;;     (%cancel-wait-for-fd fd t)     the same for those that wait for a file
;;;
;;; and calls what it finds in the pending field, at the next space test. So we
;;; only have to put it there, and to wake the thread if it is waiting.
;;;
;;; This file has a name of its own so that backtraces can leave out its frames.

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

;; Make thread t call (f) soon, on top of whatever it is doing, even if it is
;; waiting. If f returns, t goes on, or waits, as before; if f leaves by an error or a
;; continuation, that is what t does. Returns #f if t has ended.
;; There may be a value in the slot of t, which it has been given but has not taken yet.
(define (thread-interrupt! t f)
  (define (interruption) (let ((slot (thread-slot t))) (f) (set-thread-slot! t slot)))
  (define (ask)                         ; whole: or our end could leave t asleep, with a request
    (%hold!)
    (let ((done? (%record-cas! t %thread:pending #f interruption)))
      (if done? (begin (%poke t) (%wake-early! t)))
      (%let-go!)
      done?))
  (cond ((%when-not-busy! t f) #t)
        ((eq? t (%thread)) (f) #t)
        ((ask) #t)
        ((eq? (thread-waiting t) #t) #f)
        ((%thread) (%spin) (thread-interrupt! t f))     ; it has not started, or another one comes first
        (else #f)))

;; Raise c in thread t.
(define (thread-raise! t c) (thread-interrupt! t (lambda () (raise c))))

;; If t is waiting, take it out of the state of what it waits for, and wake it: `%wait'
;; returns 'again. It may have been woken by somebody else just now, or not be there yet;
;; then we do nothing: it will find what is pending by itself. The caller holds interruptions
;; of its own back.
(define (%wake-early! t)
  (let ((x (thread-waits-for t)))
    (cond ((cond ((mutex? x) (%leave-mutex! x t))
                 ((channel? x) (%leave-channel! x t))
                 ((choice? x) (and (%claim! x) (begin (%stop-timer! x) (%decide! x #f #f #t) #t)))
                 ((thread? x) (%leave-thread! x t))
                 ((waiting-room? x) (%leave-room! x t))
                 ((fixnum? x) (%cancel-wait-for-fd x t))
                 ((eq? x 'time) (%cancel-sleep t))
                 (else #f))
           (set-thread-waits-for! t 'again)
           (%ready! t)))))

;; Each takes t out of a state, unless it is not there: then returns #f.
(define (%queue-member? t q) (or (memq t (car q)) (memq t (cdr q))))
(define (%queue-without t q)
  (define (others l) (filter (lambda (x) (not (eq? x t))) l))
  (cons (others (car q)) (others (cdr q))))
(define (%leave-mutex! m t)
  (let ((state (mutex-state m)))
    (cond ((not (and (pair? state) (%queue-member? t (cdr state)))) #f)
          ((let ((q (%queue-without t (cdr state))))
             (%record-cas! m 1 state (if (%queue-empty? q) (car state) (cons (car state) q)))))
          (else (%leave-mutex! m t)))))
(define (%leave-room! room t)
  (let ((q (waiting-room-queue room)))
    (cond ((not (%queue-member? t q)) #f)
          ((%record-cas! room 1 q (%queue-without t q)))
          (else (%leave-room! room t)))))
(define (%leave-thread! other t)
  (let ((waiting (thread-waiting other)))
    (cond ((not (and (pair? waiting) (memq t waiting))) #f)
          ((%record-cas! other %thread:waiting waiting (filter (lambda (x) (not (eq? x t))) waiting)))
          (else (%leave-thread! other t)))))
(define (%leave-channel! c t)
  (let* ((s (channel-state c)) (senders (vector-ref s 2)) (receivers (vector-ref s 3)))
    (cond ((not (or (%queue-member? t senders) (%queue-member? t receivers))) #f)
          ((%channel-cas! c s (vector-ref s 0) (vector-ref s 1) (%queue-without t senders) (%queue-without t receivers)
                          (vector-ref s 4)))
          (else (%leave-channel! c t)))))

;; Called by a processor when all threads wait for each other: that is an error of the
;; main thread, where it is waiting. If its handler returns, it goes on waiting.
;; Returns #f if we cannot interrupt it: then the program ends. If it were busy, it would never
;; look at our request, and we would come back here for ever; but see `%claim'.
(define (%report-deadlock)
  (and %main-thread
       (not (pair? (thread-pending %main-thread)))
       (thread-interrupt! %main-thread
         (lambda ()
           (for-each (lambda (t) (if (not (eq? t %main-thread)) (%show-thread t stderr))) (named-threads))
           (%signal-trap 'deadlock #t #f)))))
