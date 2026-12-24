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
  name
  pending)      ; what `thread-interrupt!' wants it to call; 'closed if it is too early
                ; or too late; a pair if it has to wait: see interrupt.scm. Known to the
                ; runtime

(define %thread:resume 1)               ; numbers of fields
(define %thread:waiting 3)
(define %thread:pending 7)

(define %main-thread #f)
(define (current-thread)
  (or (%thread)
      (let ((t (make-thread #f #f '() #f #f 'main #f)))
        (set! %main-thread t)
        (%set-thread! t)
        t)))

;; Run (thunk) in a new thread. It inherits parameters and current ports, but
;; not error handlers: those belong to the stack of the parent. An error that nobody
;; handles ends the thread.
(define (spawn thunk . name)
  (let* ((parent (current-thread))      ; from now on there are threads
         (t (make-thread #f #f '() #f #f (if (pair? name) (car name) #f) 'closed))
         (handler (lambda (c) (%report-thread-error t c) (%end-thread t #f c)))
         (dynamic (cons (cons 'handlers (list handler)) (%dynamic))))
    (if (pair? name) (begin (%register! parent) (%register! t)))
    (set-thread-resume! t (lambda ()
                             (%set-dynamic! dynamic)
                             (set-thread-pending! t #f) ; now it can handle interruptions
                             (%end-thread t #t (thunk))))
    (%ready! t)
    t))

(define (%report-thread-error t c)
  (write-string (string-append "error in thread"
                               (if (thread-name t) (string-append " " (%name->string (thread-name t))) "")
                               ": " (condition->string c) "\n")
                stderr))

;; Does not return. An interruption that has arrived comes first; none can come later.
;; (Our own thread may be another one than t: see interrupt.scm.)
(define (%end-thread t ok? result)
  (let loop ()
    (let ((f (thread-pending (%thread))))
      (if (not (%record-cas! (%thread) %thread:pending f (if f #f 'closed)))
          (loop)
          (if f (begin (f) (loop))))))
  (set-thread-ok?! t ok?)
  (set-thread-result! t result)
  (if (thread-name t) (%unregister! t))
  (let loop ()
    (let ((waiting (thread-waiting t)))
      (if (%record-cas! t %thread:waiting waiting #t)
          (for-each %ready! waiting)
          (loop))))
  (%schedule))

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

(define (%from-now seconds) (+ (%clock) (inexact->exact (floor (* seconds 1000000000)))))

(define (sleep seconds)
  (let ((until (%from-now seconds)))
    (current-thread)
    (%suspend (lambda (me) (%sleep-until me until) (%schedule)))))

;;; ---------------------------------------------------------------- Files

;; Let others run until there is something to read from the file descriptor fd, or
;; room to write to it; or until so many seconds have passed: then the result is #f.
;; Rarely, it is #t in vain: be prepared to wait again. For host code; ports do this
;; by themselves.
(define (wait-for-input fd . seconds) (%wait-for fd #f seconds))
(define (wait-for-output fd . seconds) (%wait-for fd #t seconds))
(define (%wait-for fd write? seconds)
  (let ((until (if (pair? seconds) (%from-now (car seconds)) #f)))
    (current-thread)
    (if (eq? (%suspend (lambda (me) (if (%wait-for-fd fd write? me until) (%schedule) 'ready))) 'ready)
        #t
        (or (not until) (%cancel-sleep (%thread))))))

;;; ---------------------------------------------------------------- Who is there?

;; The threads that have a name, and the main one. The others would cost time to
;; keep track of; and a thread that waits for something nobody else knows can
;; simply be collected as garbage.
(define-record registry threads)
(define %registry (make-registry '()))

(define (%register! t)
  (let ((l (registry-threads %registry)))
    (if (not (or (memq t l) (%record-cas! %registry 1 l (cons t l)))) (%register! t))))
(define (%unregister! t)
  (let ((l (registry-threads %registry)))
    (if (not (%record-cas! %registry 1 l (filter (lambda (x) (not (eq? x t))) l))) (%unregister! t))))

(define (named-threads) (reverse (registry-threads %registry)))

;; The frames of a thread that is waiting or ready to run, innermost first; '()
;; if it is running, or has ended.
(define (thread-frames t)
  (let ((k (thread-resume t)))
    (cond ((or (not k) (procedure? k)) '())
          ((parked? k) (thread-frames (parked-thread k)))
          ((vector? k) (%frames-of (vector-ref k 0)))     ; it waits inside a host callback
          (else (%frames-of k)))))

;; Show what all named threads are doing.
(define (show-threads . port)
  (let ((port (if (pair? port) (car port) (current-output))))
    (for-each (lambda (t) (%show-thread t port)) (named-threads))))
(define (%show-thread t port)
  (let ((frames (filter (lambda (f) (not (%frame-from? f '("lib/dynamic.scm" "lib/errors.scm")))) (thread-frames t))))
    (write-string (string-append "thread " (%name->string (thread-name t))
                                 (cond ((eq? t (%thread)) ": this one") ((null? frames) ": running, or about to") (else ":"))
                                 "\n")
                  port)
    (show-frames frames port)))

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

;; What waits in these queues is a thread or, for `select', an offer: "I would take
;; a value here (or give this one), unless something else happens first". Offers of
;; one `select' share a choice, and the first to claim it decides. An offer whose
;; choice is made is dead; it is dropped when met.
(define-record offer choice clause value)
(define-record choice
  thread
  made?         ; claimed by changing this from #f to #t
  clause        ; the winner; then its thread goes on
  value         ; what it received
  again?)       ; nothing happened yet, but now that clause is possible: try again
(define (%claim! choice) (%record-cas! choice 2 #f #t))
(define (%decide! choice clause value again?)    ; by the one who claimed it
  (set-choice-clause! choice clause)
  (set-choice-value! choice value)
  (set-choice-again?! choice again?))

;; w was waiting and has been removed from its queue. Tell it that this is done,
;; the value being what it receives. #f if it was dead.
(define (%complete! w value)
  (cond ((thread? w) (set-thread-slot! w value) (%ready! w) #t)
        ((%claim! (offer-choice w))
         (%decide! (offer-choice w) (offer-clause w) value #f)
         (%ready! (choice-thread (offer-choice w)))
         #t)
        (else #f)))

;; Send x if that is possible without waiting. Was it?
(define (%try-send c x)
  (let* ((s (channel-state c)) (items (vector-ref s 0)) (count (vector-ref s 1))
         (senders (vector-ref s 2)) (receivers (vector-ref s 3)))
    (cond ((not (vector-ref s 4)) (error "channel-send!: channel is closed"))
          ((not (%queue-empty? receivers))
           (let ((q (%queue-ready receivers)))
             (if (%channel-cas! c s items count senders (%queue-rest q) #t)
                 (or (%complete! (%queue-first q) x) (%try-send c x))
                 (%try-send c x))))
          ((< count (channel-capacity c))
           (or (%channel-cas! c s (%queue-add items x) (+ count 1) senders receivers #t)
               (%try-send c x)))
          (else #f))))

;; Is there anything in q that w could meet? Offers of one choice cannot.
(define (%partners? q w)
  (define (partner? x)
    (not (and (offer? x) (offer? w) (eq? (offer-choice x) (offer-choice w)))))
  (if (%queue-empty? q) #f (or (any partner? (car q)) (any partner? (cdr q)))))

;; w waits until its value can be sent. #f if waiting is not necessary.
(define (%enter-senders! c w)
  (let ((s (channel-state c)))
    (cond ((or (not (vector-ref s 4)) (%partners? (vector-ref s 3) w)
               (< (vector-ref s 1) (channel-capacity c)))
           #f)
          ((%channel-cas! c s (vector-ref s 0) (vector-ref s 1) (%queue-add (vector-ref s 2) w) (vector-ref s 3) #t))
          (else (%enter-senders! c w)))))

(define (channel-send! c x)
  ;; %suspend returns 'again, or nothing if we have been waiting.
  (define (wait me) (if (%enter-senders! c me) (%schedule) 'again))
  (cond ((%try-send c x) (void))
        (else
         (set-thread-slot! (current-thread) x)
         (if (eq? (%suspend wait) 'again) (channel-send! c x) (void)))))

;; Receive a value if that is possible without waiting: leaves it in the slot of
;; `me' and returns #t.
(define (%try-receive c me)
  (let* ((s (channel-state c)) (items (vector-ref s 0)) (count (vector-ref s 1))
         (senders (vector-ref s 2)) (receivers (vector-ref s 3)) (open? (vector-ref s 4))
         (q (if (%queue-empty? senders) #f (%queue-ready senders))) (sender (if q (%queue-first q) #f)))
    (define (got value) (set-thread-slot! me value) #t)
    (cond ((and sender (thread? sender))
           ;; Take the first value; this sender's becomes the last.
           (let ((all (%queue-ready (%queue-add items (thread-slot sender)))))
             (if (%channel-cas! c s (%queue-rest all) count (%queue-rest q) receivers open?)
                 (begin (%ready! sender) (got (%queue-first all)))
                 (%try-receive c me))))
          ((> count 0)
           (let ((items (%queue-ready items)))
             (if (%channel-cas! c s (%queue-rest items) (- count 1) senders receivers open?)
                 (begin (if sender (%admit-sender c)) (got (%queue-first items)))
                 (%try-receive c me))))
          (sender                       ; an offer, and no value before it
           (if (and (%channel-cas! c s items count (%queue-rest q) receivers open?)
                    (%complete! sender #f))
               (got (offer-value sender))
               (%try-receive c me)))
          ((not open?) (got (eof-object)))
          (else #f))))

;; There is room in the channel now, and somebody may be waiting for that. The
;; value of an offer cannot be moved and its choice claimed in one step, so we
;; claim the choice and let its thread send the value.
(define (%admit-sender c)
  (let* ((s (channel-state c)) (senders (vector-ref s 2)) (count (vector-ref s 1)))
    (if (and (< count (channel-capacity c)) (not (%queue-empty? senders)))
        (let* ((q (%queue-ready senders)) (w (%queue-first q)) (thread? (thread? w)))
          (cond ((not (%channel-cas! c s (if thread? (%queue-add (vector-ref s 0) (thread-slot w)) (vector-ref s 0))
                                     (if thread? (+ count 1) count) (%queue-rest q) (vector-ref s 3) (vector-ref s 4)))
                 (%admit-sender c))
                (thread? (%ready! w))
                ((%claim! (offer-choice w))
                 (%decide! (offer-choice w) (offer-clause w) #f #t)
                 (%ready! (choice-thread (offer-choice w))))
                (else (%admit-sender c)))))))

(define (%enter-receivers! c w)
  (let ((s (channel-state c)))
    (cond ((or (not (vector-ref s 4)) (%partners? (vector-ref s 2) w) (> (vector-ref s 1) 0)) #f)
          ((%channel-cas! c s (vector-ref s 0) 0 (vector-ref s 2) (%queue-add (vector-ref s 3) w) #t))
          (else (%enter-receivers! c w)))))

;; The next value; the end-of-file object if the channel is closed and empty.
(define (channel-receive! c)
  (define (wait me) (if (%enter-receivers! c me) (%schedule) 'again))
  (let ((me (current-thread)))
    (cond ((and (not (%try-receive c me)) (eq? (%suspend wait) 'again)) (channel-receive! c))
          (else
           (let ((value (thread-slot me)))
             (set-thread-slot! me #f)
             value)))))

;; No more values will be sent. Those on their way can still be received.
(define (channel-close! c)
  (let* ((s (channel-state c)) (receivers (vector-ref s 3)))
    (if (%channel-cas! c s (vector-ref s 0) (vector-ref s 1) (vector-ref s 2) %no-queue #f)
        (for-each (lambda (w) (%complete! w (eof-object)))
                  (append (car receivers) (reverse (cdr receivers))))
        (channel-close! c))))

;; Call f on each value received, until the channel is closed.
(define (channel-for-each f c)
  (let ((x (channel-receive! c)))
    (if (not (eof-object? x)) (begin (f x) (channel-for-each f c)))))

;;; ---------------------------------------------------------------- Select

;; Do the first of these that is possible, and evaluate what follows it:
;;
;;     (select
;;       ((receive x channel) e ...)
;;       ((send channel value) e ...)
;;       ((timeout seconds) e ...)     ; nothing was possible for so long
;;       (else e ...))                 ; nothing is possible now
;;
;; If several are possible, any of them may be chosen.
(define-macro (select . clauses)
  (let ((chosen (gensym)) (operations '()) (limit #f) (else? #f))
    (define (operation! e) (set! operations (cons e operations)) (- (length operations) 1))
    (let ((cases
           (map (lambda (clause)
                  (match clause
                    ((('receive x c) . body)
                     `((,(operation! `(cons ,c #f))) (let ((,x (cdr ,chosen))) (void) . ,body)))
                    ((('send c value) . body)
                     `((,(operation! `(cons ,c (list ,value)))) (void) . ,body))
                    ((('timeout seconds) . body) (set! limit seconds) `((timeout) (void) . ,body))
                    (('else . body) (set! else? #t) `((else) (void) . ,body))
                    (_ (error "select: bad clause" clause))))
                clauses)))
      `(let ((,chosen (%select (vector . ,(reverse operations)) ,limit ,else?)))
         (case (car ,chosen) . ,cases)))))

;; operations: (channel . #f) to receive, (channel value) to send. Returns the
;; number of the one done, or timeout or else; with the value received.
(define (%select operations seconds else?)
  (define me (current-thread))
  (define n (vector-length operations))
  (define until (if seconds (%from-now seconds) #f))

  (define (try-one i)
    (let* ((o (vector-ref operations i)) (c (car o)))
      (cond ((cdr o) (if (%try-send c (cadr o)) (cons i #f) #f))
            ((%try-receive c me)
             (let ((value (thread-slot me))) (set-thread-slot! me #f) (cons i value)))
            (else #f))))
  (define (try-all i left)
    (cond ((= left 0) #f)
          ((try-one i))
          (else (try-all (if (= (+ i 1) n) 0 (+ i 1)) (- left 1)))))

  ;; Make an offer for each operation. If one is possible after all, we claim our
  ;; own choice, unless somebody was faster, and start over.
  (define (make-offers choice)
    (let loop ((i 0))
      (cond ((or (= i n) (choice-made? choice)) (%schedule))
            ((let ((o (vector-ref operations i)))
               (if (cdr o)
                   (%enter-senders! (car o) (make-offer choice i (cadr o)))
                   (%enter-receivers! (car o) (make-offer choice i #f))))
             ;; If the choice was made meanwhile, our thread may have cleaned the
             ;; queues before this offer was there.
             (if (choice-made? choice) (%withdraw! (car (vector-ref operations i)) choice))
             (loop (+ i 1)))
            ((%claim! choice) (%decide! choice i #f #t))
            (else (%schedule)))))
  ;; Its timer is a thread that has only this to do.
  (define (new-timer choice)
    (make-thread (lambda ()
                   (if (%claim! choice)
                       (begin (%decide! choice 'timeout #f #f) (%ready! me)))
                   (%schedule))
                 #f '() #f #f #f #f))
  (define (wait)
    (let* ((choice (make-choice me #f #f #f #f)) (timer (if until (new-timer choice) #f)))
      ;; The timer may wake us at once: so it, too, starts once our stack is saved.
      (%suspend (lambda (me) (if until (%sleep-until timer until)) (make-offers choice)))
      (if until (%cancel-sleep timer))
      (let loop ((i 0)) (if (< i n) (begin (%withdraw! (car (vector-ref operations i)) choice) (loop (+ i 1)))))
      (if (choice-again? choice)
          (or (try-one (choice-clause choice)) (go))      ; this one first: we were asked to
          (cons (choice-clause choice) (choice-value choice)))))
  (define (go)
    (cond ((if (= n 0) #f (try-all (remainder (quotient (%clock) 64) n) n)))
          (else? '(else))
          ((and until (>= (%clock) until)) '(timeout))
          (else (wait))))
  (go))

;; Remove offers that are dead, now that their choice is made.
(define (%withdraw! c choice)
  (define (alive l) (filter (lambda (w) (not (and (offer? w) (eq? (offer-choice w) choice)))) l))
  (define (clean q) (if (%queue-empty? q) q (cons (alive (car q)) (alive (cdr q)))))
  (let ((s (channel-state c)))
    (if (not (%channel-cas! c s (vector-ref s 0) (vector-ref s 1) (clean (vector-ref s 2)) (clean (vector-ref s 3))
                            (vector-ref s 4)))
        (%withdraw! c choice))))
