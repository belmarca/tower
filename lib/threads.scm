;;; threads.scm -- green threads, and ways for them to work together.
;;;
;;; Threads are cheap: a record and as much stack as they use. They run on all
;;; cores, are interrupted after some milliseconds, and cost little to switch.
;;; The system provides (see runtime/c/scheduler.c):
;;;
;;;     (%thread)            the current thread, #f if there is only one
;;;     (%suspend f)         save the current thread, call (f thread); if f
;;;                          returns, go on
;;;     (%schedule)          run another thread, forgetting the current stack
;;;     (%ready! t)          t may run again
;;;     (%record-cas! r i old new)
;;;                          if field i of r is `old', make it `new', in one step
;;;
;;; Everything here is made of these. The pattern is always the same: the state
;;; of a mutex, channel... is one field, holding immutable data. To change it,
;;; compute the new state from the old, then compare-and-swap; if somebody was
;;; faster, start over. A thread that has to wait makes itself part of the state,
;;; inside of `%suspend', so that whoever wakes it finds its stack saved.

(define-record thread
  resume        ; how to go on: known to the runtime, must be first
  slot          ; a value passed between a waiting thread and the one waking it
  waiting       ; list of the threads waiting for the end of this one; then #t
  ok?           ; did it end normally?
  result        ; its value; or the object raised
  name)

(define %thread:waiting 3)              ; number of the field

(define (current-thread)
  (or (%thread)
      (let ((t (make-thread #f #f '() #f #f 'main)))
        (%set-thread! t)
        t)))

;; Run (thunk) in a new thread. It inherits parameters and current ports, but
;; not error handlers: those belong to the stack of the parent.
(define (spawn thunk . name)
  (current-thread)                      ; from now on there are threads
  (let ((t (make-thread #f #f '() #f #f (if (pair? name) (car name) #f)))
        (dynamic (cons (cons 'handlers '()) (%dynamic))))
    (set-thread-resume! t (lambda () (%set-dynamic! dynamic) (%run-thread t thunk)))
    (%ready! t)
    t))

(define (%run-thread t thunk)
  (set-thread-result! t
    (try (lambda () (let ((value (thunk))) (set-thread-ok?! t #t) value))
         (lambda (c)
           (write-string (string-append "error in thread"
                                        (if (thread-name t) (string-append " " (%name->string (thread-name t))) "")
                                        ": " (condition->string c) "\n")
                         stderr)
           c)))
  (let loop ()
    (let ((waiting (thread-waiting t)))
      (if (%record-cas! t %thread:waiting waiting #t)
          (for-each %ready! waiting)
          (loop)))))

(define (%name->string x) (with-output-to-string (lambda () (display x))))

;; Wait until t has ended. Returns its value, or raises what ended it.
(define (thread-join t)
  (define (wait me)                     ; returns if there is no need to
    (let ((waiting (thread-waiting t)))
      (cond ((eq? waiting #t) #f)
            ((%record-cas! t %thread:waiting waiting (cons me waiting)) (%schedule))
            (else (wait me)))))
  (current-thread)
  (if (not (eq? (thread-waiting t) #t)) (%suspend wait))
  (if (thread-ok? t) (thread-result t) (raise (thread-result t))))

(define (thread-yield) (if (%thread) (%yield) #f))

(define (sleep seconds)
  (let ((until (+ (%clock) (inexact->exact (floor (* seconds 1000000000))))))
    (current-thread)
    (%suspend (lambda (me) (%sleep-until me until) (%schedule)))))

;;; ---------------------------------------------------------------- Futures

;; (future e): e, computed by another thread; (touch f) waits for its value.
(define-macro (future . body) `(spawn (lambda () ,@body)))
(define (touch f) (thread-join f))

;; (parallel e ...): the list of the values, computed at the same time.
(define-macro (parallel . l)
  `(map thread-join (list ,@(map (lambda (e) `(future ,e)) l))))

(define (parallel-map f l)
  (map thread-join (map (lambda (x) (spawn (lambda () (f x)))) l)))

;;; ---------------------------------------------------------------- Queues

;; Immutable, first in first out: (front . back), back being in reverse order.
;; Adding and removing take constant time on average.
(define %no-queue '(() . ()))
(define (%queue-empty? q) (and (null? (car q)) (null? (cdr q))))
(define (%queue-add q x) (cons (car q) (cons x (cdr q))))
;; The same queue, if it is not empty, with a front that is not empty.
(define (%queue-ready q) (if (null? (car q)) (cons (reverse (cdr q)) '()) q))
(define (%queue-first q) (caar q))      ; of a ready queue
(define (%queue-rest q) (cons (cdar q) (cdr q)))

;;; ---------------------------------------------------------------- Mutexes

(define-record mutex
  state)        ; #f: free; #t: locked; a queue: locked, and these threads wait

(define (new-mutex) (make-mutex #f))

(define (mutex-lock! m)
  (define (wait me)                     ; returns if we got it after all
    (let ((state (mutex-state m)))
      (cond ((not state)
             (if (not (%record-cas! m 1 #f #t)) (wait me)))
            ((%record-cas! m 1 state (%queue-add (if (eq? state #t) %no-queue state) me))
             (%schedule))
            (else (wait me)))))
  (if (not (%record-cas! m 1 #f #t))
      (begin (current-thread) (%suspend wait))))

;; If somebody waits, the mutex becomes theirs without being free in between.
(define (mutex-unlock! m)
  (let ((state (mutex-state m)))
    (cond ((eq? state #t)
           (if (not (%record-cas! m 1 #t #f)) (mutex-unlock! m)))
          ((not state) (error "mutex-unlock!: not locked"))
          (else
           (let* ((q (%queue-ready state)) (rest (%queue-rest q)))
             (if (%record-cas! m 1 state (if (%queue-empty? rest) #t rest))
                 (%ready! (%queue-first q))
                 (mutex-unlock! m)))))))

;; The value of the body, evaluated while holding m. An error releases it.
(define-macro (with-mutex m . body) `(call-with-mutex ,m (lambda () ,@body)))
(define (call-with-mutex m thunk)
  (mutex-lock! m)
  (let ((value (try thunk (lambda (c) (mutex-unlock! m) (raise c)))))
    (mutex-unlock! m)
    value))

;;; ---------------------------------------------------------------- Conditions

(define-record waiting-room queue)      ; what others call a condition variable

(define (new-waiting-room) (make-waiting-room %no-queue))

;; Release m and wait to be notified, then take m again. As usual, test what you
;; are waiting for in a loop.
(define (wait-in! room m)
  (define (enter me)
    (let ((q (waiting-room-queue room)))
      (if (%record-cas! room 1 q (%queue-add q me))
          (begin (mutex-unlock! m) (%schedule))
          (enter me))))
  (current-thread)
  (%suspend enter)
  (mutex-lock! m))

(define (notify-one! room)
  (let ((state (waiting-room-queue room)))
    (if (not (%queue-empty? state))
        (let ((q (%queue-ready state)))
          (if (%record-cas! room 1 state (%queue-rest q))
              (%ready! (%queue-first q))
              (notify-one! room))))))

(define (notify-all! room)
  (let ((state (waiting-room-queue room)))
    (if (%record-cas! room 1 state %no-queue)
        (begin (for-each %ready! (car state))
               (for-each %ready! (reverse (cdr state))))
        (notify-all! room))))

;;; ---------------------------------------------------------------- Channels

;; A channel carries values from senders to receivers. Up to `capacity' values
;; can be on their way; beyond, senders wait. With capacity 0, sender and
;; receiver meet.
(define-record channel state capacity)

;; Its state is an immutable vector:
;;     items      queue of the values on their way
;;     count      their number
;;     senders    queue of waiting threads, the value being in their slot
;;     receivers  queue of waiting threads
;;     open?
(define (new-channel . capacity)
  (make-channel (vector %no-queue 0 %no-queue %no-queue #t) (if (pair? capacity) (car capacity) 0)))

(define (%channel-cas! c old items count senders receivers open?)
  (%record-cas! c 1 old (vector items count senders receivers open?)))

(define (channel-send! c x)
  ;; Returns #f if it has to wait, but only once `me' is in the state.
  (define (send me)
    (let* ((s (channel-state c)) (items (vector-ref s 0)) (count (vector-ref s 1))
           (senders (vector-ref s 2)) (receivers (vector-ref s 3)))
      (cond ((not (vector-ref s 4)) (error "channel-send!: channel is closed"))
            ((not (%queue-empty? receivers))
             (let* ((q (%queue-ready receivers)) (receiver (%queue-first q)))
               (if (%channel-cas! c s items count senders (%queue-rest q) #t)
                   (begin (set-thread-slot! receiver x) (%ready! receiver) #t)
                   (send me))))
            ((< count (channel-capacity c))
             (if (%channel-cas! c s (%queue-add items x) (+ count 1) senders receivers #t)
                 #t
                 (send me)))
            ((not me) #f)
            (else
             (set-thread-slot! me x)
             (if (%channel-cas! c s items count (%queue-add senders me) receivers #t)
                 #f
                 (send me))))))
  (if (not (send #f))
      (begin (current-thread)
             (%suspend (lambda (me) (if (not (send me)) (%schedule))))
             (void))))

;; The next value; the end-of-file object if the channel is closed and empty.
(define (channel-receive! c)
  ;; Leaves the value in the slot of `me'. Returns #f if it has to wait, in which
  ;; case, if wait? is true, `me' is now in the state.
  (define (receive me wait?)
    (let* ((s (channel-state c)) (items (vector-ref s 0)) (count (vector-ref s 1))
           (senders (vector-ref s 2)) (receivers (vector-ref s 3)) (open? (vector-ref s 4)))
      (cond ((not (%queue-empty? senders))
             ;; Take the first value; the first sender's becomes the last.
             (let* ((q (%queue-ready senders)) (sender (%queue-first q))
                    (all (%queue-ready (%queue-add items (thread-slot sender)))))
               (if (%channel-cas! c s (%queue-rest all) count (%queue-rest q) receivers open?)
                   (begin (set-thread-slot! me (%queue-first all)) (%ready! sender) #t)
                   (receive me wait?))))
            ((> count 0)
             (let ((q (%queue-ready items)))
               (if (%channel-cas! c s (%queue-rest q) (- count 1) senders receivers open?)
                   (begin (set-thread-slot! me (%queue-first q)) #t)
                   (receive me wait?))))
            ((not open?) (set-thread-slot! me (eof-object)) #t)
            ((not wait?) #f)
            ((%channel-cas! c s items count senders (%queue-add receivers me) #t) #f)
            (else (receive me wait?)))))
  (let ((me (current-thread)))
    (if (not (receive me #f))
        (%suspend (lambda (me) (if (not (receive me #t)) (%schedule)))))
    (let ((value (thread-slot me)))
      (set-thread-slot! me #f)
      value)))

;; No more values will be sent. Those on their way can still be received.
(define (channel-close! c)
  (let* ((s (channel-state c)) (receivers (vector-ref s 3)))
    (if (%channel-cas! c s (vector-ref s 0) (vector-ref s 1) (vector-ref s 2) %no-queue #f)
        (for-each (lambda (t) (set-thread-slot! t (eof-object)) (%ready! t))
                  (append (car receivers) (reverse (cdr receivers))))
        (channel-close! c))))

;; Call f on each value received, until the channel is closed.
(define (channel-for-each f c)
  (let ((x (channel-receive! c)))
    (if (not (eof-object? x)) (begin (f x) (channel-for-each f c)))))
