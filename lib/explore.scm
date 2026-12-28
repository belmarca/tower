;;; explore.scm -- run a small concurrent program under all schedules.
;;;
;;;     (check-schedules thunk option value ...)
;;;
;;; calls (thunk) again and again, each time with another order of the steps of its
;;; threads, and reports the first order in which something goes wrong. Only in programs
;;; run by `tower explore', see docs/REPLAY.md. The compiler and the runtime then
;;; call the procedure given to %explore before each access to shared data
;;; (src/steps.scm, runtime/c/explore.h): these are the steps.
;;;
;;; What runs here are not threads but *contexts*: processors, each of which runs a thread
;;; until it waits or ends, and then is no more. Every thread that is made ready gets a
;;; new one at once. While a processor is still on its way from a thread
;;; that waits, another may run that thread already, as in reality. With as many
;;; processors as anybody could want, all that fewer of them could do is included: a
;;; thread that is ready but has no processor is one whose context is not chosen.
;;;
;;; Two steps depend on each other if they are about the same place, and one of them
;;; changes it. Schedules that differ only in the order of independent steps give the
;;; same results, and one of them is enough. To find the others we look at each schedule
;;; for steps that are dependent and could have come the other way around, and
;;; go back there (Abdulla, Aronis, Jonsson, Sagonas: Optimal dynamic partial order
;;; reduction, POPL 2014; ours are its "source sets", with sleep sets).

;;; ---------------------------------------------------------------- Steps

;; Numbers of the operations: as in runtime/c/explore.h, then our own.
(define %op:read 0)
(define %op:write 1)
(define %op:cas 2)
(define %op:suspend 3)
(define %op:end 4)
(define %op:failed 5)
(define %op:poke 6)
(define %op:sleep 7)
(define %op:cancel 8)
(define %op:clock 9)
(define %op:await 10)
(define %op:run 11)                     ; a processor says that it runs the thread
(define %op:look 12)                    ; then it looks whether somebody wants to interrupt it
(define %op:let-go 13)                  ; from here on, it can be interrupted again: see HOLD in runtime/c/vm.h
(define %op:choose 14)                  ; any of 0 ... object - 1
(define %op:start 15)                   ; of a new context
(define %op:wake 16)                    ; the timer of a thread
(define %op:private 17)                 ; object: a primitive that only concerns the thread itself, but also when it can be interrupted

;; What a context can do at a step, besides going on, or choosing a number:
(define %notice -1)                     ; an interruption, then the step
(define %tick -2)                       ; let another thread have the processor, then the step
(define %signal -3)                     ; call the handler of a signal, then the step

(define-record %context
  index         ; order of creation, in this run
  id            ; a number that is the same in all runs: see %new-id
  go            ; to go on: a continuation, or for %op:start a procedure
  op object field old at        ; its next step, and where that is in the source
  thread        ; or #f
  leaving?      ; somebody else may run its thread already
  held?         ; it holds interruptions back
  clock         ; which steps have happened before its next one: see Order
  children      ; number of contexts it has created
  poked?        ; its thread must notice interruptions before it waits
  missed?)      ; it was poked while it held them back

(define %contexts '())                  ; those that have not ended, the latest first
(define %context-count 0)
(define %running #f)

;; Numbers that are the same in all runs in which a context has the same history:
;; (creator, how many others it had created before) -> number.
(define %ids (make-table))
(define (%new-id creator)
  (let ((key (if creator (+ (* 4096 (+ 1 (%context-id creator))) (%context-children creator)) 0)))
    (if creator (set-%context-children! creator (+ 1 (%context-children creator))))
    (or (table-ref %ids key #f)
        (let ((id (table-count %ids))) (table-set! %ids key id) id))))

(define (%new-context! creator op go object field)
  (let ((c (make-%context %context-count (%new-id creator) go op object field #f %at #f #f #f
                          (if creator (%context-clock creator) (vector)) 0 #f #f)))
    (set! %context-count (+ %context-count 1))
    (set! %contexts (cons c %contexts))
    c))
(define (%end-context! c) (set! %contexts (filter (lambda (x) (not (eq? x c))) %contexts)))
(define (%find-context id) (find (lambda (c) (= (%context-id c) id)) %contexts))

(define (%interrupted? c)               ; does its thread have an interruption to notice?
  (let ((t (%context-thread c)))
    (and t (not (%context-held? c)) (not (= (%context-op c) %op:look)) (procedure? (thread-pending t)))))

;; A thread that waits in a loop for a change may only go on when another one has changed
;; something it has looked at since it last waited there: else it would do the same again.
;; What a thread has seen, or a context without one: (it entry ...), the latest first. An entry is
;; (place . changes), the changes being those by others until then; or (#f . at) where it waited.
(define %seen '())
(define (%seen-by c)
  (let ((key (if (and (%context-thread c) (not (%context-leaving? c))) (%context-thread c) c)))
    (or (assq key %seen) (begin (set! %seen (cons (list key) %seen)) (car %seen)))))
(define (%see! seen entry) (set-cdr! seen (cons entry (cdr seen))))

(define (%news c)
  (let loop ((l (cdr (%seen-by c))) (news '()))
    (cond ((or (null? l) (and (not (caar l)) (eq? (cdar l) (%context-at c)))) news)
          ((or (not (caar l)) (= (%place-changes (caar l)) (cdar l))) (loop (cdr l) news))
          (else (loop (cdr l) (cons (car l) news))))))
;; Or if it is interrupted: we count on that only if somebody has asked for a space test to fail.
(define (%asked? c) (and (%context-poked? c) (%interrupted? c)))
(define (%enabled? c) (or (not (= (%context-op c) %op:await)) (pair? (%news c)) (%asked? c)))

;; All that c could do now.
(define (%alternatives c)
  (let* ((op (%context-op c)) (interrupted (if (%interrupted? c) (list %notice) '()))
         (notice (if (and %signal-handler (not (%context-held? c)) (%context-thread c) (not (= op %op:look)))
                     (append interrupted (list %signal)) interrupted)))
    (cond ((= op %op:choose) (iota (%context-object c)))
          ((= op %op:await) (append (if (pair? (%news c)) '(0) '()) (if (%asked? c) notice '())))
          ((= op %op:suspend) (if (and (%context-poked? c) (pair? interrupted)) notice (cons 0 notice)))
          ((and (> %ticks-left 0) (not (= op %op:look)) (%context-thread c) (not (%context-held? c))) (cons 0 (append notice (list %tick))))
          (else (cons 0 notice)))))

;;; ---------------------------------------------------------------- Order

;; The steps of a run are numbered. A clock is a vector that says for each context,
;; by index, which of its steps have happened before: those with a smaller number.
(define %step-count 0)
(define %step-contexts (make-vector 256 #f))
(define %step-clocks (make-vector 256 #f))
(define %step-threads (make-vector 256 #f))     ; the thread, if it could be interrupted

(define (%clock-ref clock i) (if (< i (vector-length clock)) (vector-ref clock i) 0))
(define (%before? i clock) (> (%clock-ref clock (%context-index (vector-ref %step-contexts i))) i))
(define (%merge a b)                    ; a new clock
  (let* ((n (max (vector-length a) (vector-length b))) (r (make-vector n 0)))
    (let loop ((i 0))
      (if (< i n) (begin (vector-set! r i (max (%clock-ref a i) (%clock-ref b i))) (loop (+ i 1))) r))))

;; A place: a field of an object. Of a thread, there are also `poked', `running' and `asleep'.
(define-record %place object field changes last-change readers) ; the latter two are numbers of steps
(define %shared-places '())
(define (%place object field)
  (or (%find-place object field)
      (let ((p (make-%place object field 0 #f '()))) (set! %shared-places (cons p %shared-places)) p)))
(define (%find-place object field)
  (let loop ((l %shared-places))
    (cond ((null? l) #f)
          ((and (eq? (%place-object (car l)) object) (eq? (%place-field (car l)) field)) (car l))
          (else (loop (cdr l))))))

;; What the next step of c is about: ((place . change?) ...)
(define (%effects c alternative)
  (let ((op (%context-op c)) (object (%context-object c)) (field (%context-field c)) (t (%context-thread c)))
    (append
     (cond ((= alternative %notice) (list (cons (%place t %thread:pending) #t)))
           ((= alternative %tick) '())
           ((= alternative %signal) '())
           ((= op %op:read) (list (cons (%place object field) #f)))
           ((or (= op %op:write) (= op %op:suspend)) (list (cons (%place object field) #t)))
           ((= op %op:cas) (list (cons (%place object field) (eq? (%record-ref object field) (%context-old c)))))
           ((= op %op:poke) (list (cons (%place object 'poked) #t) (cons (%place object 'running) #f)))
           ((= op %op:run) (list (cons (%place object 'running) #t)))
           ((= op %op:look) (list (cons (%place object field) #f)))
           ((= op %op:let-go) (list (cons (%place object 'poked) #f)))
           ((or (= op %op:sleep) (= op %op:cancel)) (list (cons (%place object 'asleep) #t)))
           ((= op %op:wake) (list (cons (%place object 'asleep) #t) (cons (%place 'time 0) #t)))
           ((= op %op:clock) (list (cons (%place 'time 0) #f)))
           (else '()))
     ;; Whenever a thread runs, it may notice what others have asked it to do.
     (if (and %interruptions? t (not (%context-held? c)) (not (= op %op:look)))
         (list (cons (%place t %thread:pending) #f) (cons (%place t 'poked) #f))
         '()))))
(define %interruptions? #f)             ; in this run, has a thread changed the `pending' of another?

;; Steps before this one that depend on it.
(define (%conflicts c effects)
  (let loop ((l effects) (found '()))
    (if (null? l) found
        (let* ((p (caar l)) (change? (cdar l))
               (found (if (%place-last-change p) (cons (%place-last-change p) found) found))
               (found (if change? (append (%place-readers p) found) found)))
          (loop (cdr l)
                (if (and change? (memq (%place-field p) '(7 poked)) (thread? (%place-object p))
                         (not (eq? (%place-object p) (%context-thread c))))
                    (begin (set! %interruptions? #t)
                           (let ((i (%last-step-of (%place-object p)))) (if i (cons i found) found)))
                    found))))))
(define (%last-step-of t)
  (let loop ((i (- %step-count 1)))
    (cond ((< i 0) #f) ((eq? (vector-ref %step-threads i) t) i) (else (loop (- i 1))))))

;; Context c makes its next step, number %step-count.
(define (%perform! c alternative)
  (let* ((n %step-count) (await? (and (= (%context-op c) %op:await) (= alternative 0)))
         (effects (if await? '() (%effects c alternative)))
         (conflicts (if await? (map (lambda (s) (%place-last-change (car s))) (%news c)) (%conflicts c effects)))
         (before (%context-clock c)) (index (%context-index c)) (seen (%seen-by c))
         (clock (fold-left (lambda (clock i) (%merge clock (vector-ref %step-clocks i)))
                           (%merge before (make-vector (+ index 1) 0)) conflicts)))
    (vector-set! clock index (+ n 1))
    (if (= n (vector-length %step-contexts))
        (begin (set! %step-contexts (vector-grow %step-contexts (* 2 n)))
               (set! %step-clocks (vector-grow %step-clocks (* 2 n)))
               (set! %step-threads (vector-grow %step-threads (* 2 n)))))
    (vector-set! %step-contexts n c)
    (vector-set! %step-clocks n clock)
    (vector-set! %step-threads n (if (%context-held? c) #f (%context-thread c)))
    (set! %step-count (+ n 1))
    (if (not await?)
        (for-each (lambda (i)
                    ;; Could i have come after us? Not if something else keeps them in order.
                    (if (and (not (%before? i before))
                             (not (any (lambda (j) (and (> j i) (%before? i (vector-ref %step-clocks j)))) conflicts)))
                        (%race! i n)))
                  conflicts))
    (set-%context-clock! c clock)
    (for-each (lambda (e)
                (let ((p (car e)))
                  (if (cdr e)
                      (begin (set-%place-changes! p (+ (%place-changes p) 1))
                             (set-%place-last-change! p n)
                             (set-%place-readers! p '()))
                      (set-%place-readers! p (cons n (%place-readers p))))
                  (if (cdr e)
                      (for-each (lambda (s) (if (eq? (car s) p) (set-cdr! s (+ (cdr s) 1)))) (cdr seen))   ; that was us
                      (%see! seen (cons p (%place-changes p))))))
              effects)
    (if await? (%see! seen (cons #f (%context-at c))))
    (set! %last-effects effects)))
(define %last-effects '())

;; Does the next step of c depend on the last one, made by another context?
(define (%woken? c)
  (let ((op (%context-op c)))
    (or (= op %op:await)
        (any (lambda (mine)
               (any (lambda (theirs) (and (eq? (car mine) (car theirs))
                                          (or (cdr mine) (cdr theirs) (= op %op:cas))))
                    %last-effects))
             (%effects c 0)))))

;;; ---------------------------------------------------------------- The tree of schedules

;; What we decided at each step of the run, and what remains to be tried there. This is all
;; that we keep from one run to the next; the numbers are those of contexts.
(define-record %node
  id            ; the context chosen
  alternative   ; which of the things that it could do
  others        ; its alternatives that remain; #f: we do not know them yet
  try           ; contexts to be tried, this one and the done ones among them
  done
  sleep         ; they need not be tried: it would come to the same as something done before
  enabled       ; all that could go on
  last          ; the one that made the step before, if it could go on: others preempt it
  preemptions)  ; so far
(define %nodes (make-vector 256 #f))
(define %node-count 0)                  ; those that decide the next run

(define %bound #f)                      ; number of preemptions allowed; #f: any
(define %cut? #f)                       ; has the bound excluded anything?
(define %reduce? #t)                    ; #f: try really all schedules, to test the reduction

(define (%cost node id) (+ (%node-preemptions node) (if (and (%node-last node) (not (= id (%node-last node)))) 1 0)))

;; Steps i and n, the latest, depend on each other, and nothing else orders them. The
;; schedules in which n comes first begin, at i, with one of the contexts that are
;; the first to do something among those steps that do not depend on i.
(define (%race! i n)
  (let ((node (vector-ref %nodes i)))
    (if %bound
        ;; To stay below a bound we may have to switch earlier, where it costs nothing
        ;; (Coons, Musuvathi, McKinley: Bounded partial-order reduction, OOPSLA 2013).
        (let ((id (%context-id (vector-ref %step-contexts n))))
          (define (try! node)
            (for-each (lambda (id) (if (not (memv id (%node-try node))) (set-%node-try! node (cons id (%node-try node)))))
                      (if (memv id (%node-enabled node)) (list id) (%node-enabled node))))
          (try! node)
          (let loop ((i i))
            (if (and (> i 0) (eq? (vector-ref %step-contexts (- i 1)) (vector-ref %step-contexts i))) (loop (- i 1))
                (try! (vector-ref %nodes i)))))
        (let loop ((k (+ i 1)) (between '()) (first '()))       ; steps after i, not depending on it
          (cond ((<= k n)
                 (if (and (< k n) (%before? i (vector-ref %step-clocks k)))
                     (loop (+ k 1) between first)
                     (let ((clock (vector-ref %step-clocks k)))
                       (loop (+ k 1) (cons k between)
                             (if (any (lambda (j) (%before? j clock)) between) first
                                 (cons (%context-id (vector-ref %step-contexts k)) first))))))
                ((not (any (lambda (id) (memv id (%node-try node))) first))
                 (set-%node-try! node (cons (car first) (%node-try node)))))))))

;; The first time that we come here: go on with the same context if possible.
(define (%new-node! n)
  (let* ((previous (if (= n 0) #f (vector-ref %nodes (- n 1))))
         (enabled (reverse (map %context-id (filter %enabled? %contexts))))
         (sleep (if (or %bound (not previous) (not %reduce?)) '()
                    (filter (lambda (id)
                              (let ((c (%find-context id))) (and c (not (= id (%node-id previous))) (not (%woken? c)))))
                            (append (%node-sleep previous) (%node-done previous)))))
         (last (if (and previous (memv (%node-id previous) enabled)) (%node-id previous) #f))
         (l (filter (lambda (id) (not (memv id sleep))) enabled)))
    (cond ((null? enabled) (%leave! 'end))
          ((null? l) (%leave! 'redundant)))
    (let* ((forced (if (pair? %forced) (%forced-choice!) #f))
           (id (cond (forced (car forced)) ((and last (memv last l)) last) (else (car l)))))
      (if (= n (vector-length %nodes)) (set! %nodes (vector-grow %nodes (* 2 n))))
      (vector-set! %nodes n
        (make-%node id (if forced (cdr forced) #f) (if forced '() #f) (if %reduce? (list id) enabled) '() (if %reduce? sleep '()) enabled last
                    (if previous (%cost previous (%node-id previous)) 0)))
      (set! %node-count (+ n 1)))))

;; Prepare the next run: the latest step with something left to try. #f if there is none.
(define (%next-schedule!)
  (let loop ((n (- %node-count 1)))
    (if (< n 0) #f
        (let ((node (vector-ref %nodes n)))
          (cond ((pair? (%node-others node))
                 (set-%node-alternative! node (car (%node-others node)))
                 (set-%node-others! node (cdr (%node-others node)))
                 (set! %node-count (+ n 1))
                 #t)
                (else
                 (set-%node-done! node (cons (%node-id node) (%node-done node)))
                 (let next ()
                   (let ((id (find (lambda (id) (not (or (memv id (%node-done node)) (memv id (%node-sleep node))))) (%node-try node))))
                     (cond ((not id) (loop (- n 1)))
                           ((and %bound (> (%cost node id) %bound))
                            (set! %cut? #t)
                            (set-%node-done! node (cons id (%node-done node)))
                            (next))
                           (else
                            (set-%node-id! node id)
                            (set-%node-others! node #f)
                            (set! %node-count (+ n 1))
                            #t))))))))))

;;; ---------------------------------------------------------------- A run

(define %time 0)                        ; nanoseconds; moves when a timer ends
(define %ticks-left 0)
(define %spawned '())                   ; threads, the latest first
(define %leave! #f)                     ; ends the run, with its outcome
(define %step-limit 5000)
(define %signal-handler #f)             ; until it has been called in this run
(define %alternative 0)

;; Called by the runtime before each step, on the stack of the context that makes it. leaving: as
;; in runtime/c/vm.h, a number.
(define (%explorer op object field old leaving poked?)
  (let ((c %running))
    (define ours? (and (= op %op:private) (not (%thread))))     ; see %tell
    (if (and %trace? (not ours?)) (%tell %finish-line!))
    (cond (ours? 0)
          ((= op %op:end) (%end-context! c) (%resume! (%choose!)))
          ((= op %op:failed) (%leave! (list 'failed (symbol->string object))))
          ((and (< op 3) (not (record? object)) (not (vector? object)) (not (f64vector? object)) (not (symbol? object))) 0)     ; an error, soon
          (else
           (set-%context-op! c op)
           (set-%context-object! c object)
           (set-%context-field! c field)
           (set-%context-old! c old)
           (set-%context-at! c %at)
           (set-%context-thread! c (%thread))
           (set-%context-leaving?! c (>= leaving 256))
           (set-%context-held?! c (> leaving 1))
           (if poked? (set-%context-poked?! c #t))
           (if %trace? (call/cc (lambda (k) (set! %trace-frames (continuation-frames k)))))
           (let ((next (%choose!)))
             (if (eq? next c) (%answer)
                 (call/cc (lambda (k) (set-%context-go! c k) (%resume! next)))))))))

(define (%resume! c)
  (let ((go (%context-go c)))
    (set! %running c)
    (set! %at (%context-at c))
    (set-%context-go! c #f)
    (if (%context-missed? c) (begin (set-%context-missed?! c #f) (%miss!)))
    (if (= (%context-op c) %op:start) (go) (go (%answer)))))
(define (%answer)                       ; what the runtime shall do
  (if (= %alternative %signal) (let ((f %signal-handler)) (set! %signal-handler #f) f) %alternative))

;; New contexts for the threads that c has made ready.
(define (%start-ready! c)
  (let ((t (%made-ready)))
    (if t
        (begin
          (if (eq? (thread-pending t) 'closed) (set! %spawned (cons t %spawned)))
          (%new-context! c %op:start (lambda () (%run-ready t)) t #f)
          (%start-ready! c)))))

;; Choose a context, let it make its step, as far as we know about it; return it.
(define (%choose!)
  (%start-ready! %running)
  (let ((n %step-count))
    (if (>= n %step-limit) (%leave! 'endless))
    (if (>= n %node-count) (%new-node! n))
    (let* ((node (vector-ref %nodes n)) (c (%find-context (%node-id node))))
      (if (not c) (%leave! 'changes))
      (if (not (%node-others node))
          (let ((l (%alternatives c)))
            (set-%node-alternative! node (car l))
            (set-%node-others! node (cdr l))))
      (set! %alternative (%node-alternative node))
      (if %trace? (%tell (lambda () (%start-line! c %alternative))))
      (%perform! c %alternative)
      (let ((op (%context-op c)))
        (cond ((= %alternative %notice) (set-%context-poked?! c #f))
              ((= %alternative %tick) (set! %ticks-left (- %ticks-left 1)))
              ((= op %op:poke)
               ;; One that holds interruptions back may react at once, in vain.
               (for-each (lambda (x)
                           (if (eq? (%context-thread x) (%context-object c))
                               (if (%context-held? x) (set-%context-missed?! x #t) (set-%context-poked?! x #t))))
                         %contexts))
              ((= op %op:sleep)
               (%new-context! c %op:wake #f (%context-object c) (%context-field c)))))
      (if (= (%context-op c) %op:wake)  ; that is for us to do
          (begin
            (if (%wake (%context-object c))
                (begin (set! %time (max %time (%context-field c)))
                       (%set-clock! %time)
                       (%ready! (%context-object c))
                       (%start-ready! c)))
            (if %trace? (%tell %finish-line!))
            (%end-context! c)
            (%choose!))
          c))))

;; Run (thunk) with the schedule given by %nodes, and beyond that a new one. Returns #f
;; if all is well, `redundant', or what went wrong. main: the first thread.
(define (%run thunk ticks)
  (let ((saved-thread (%thread)) (saved-dynamic (%dynamic)) (main (make-thread #f #f '() #f #f 'main #f #f #f)))
    (define (failed t) (lambda (c) (%leave! (list 'error t c (call/cc error-frames)))))
    (let ((outcome
           (call/cc
            (lambda (leave)
              (set! %leave! leave)
              (set! %contexts '())
              (set! %context-count 0)
              (set! %step-count 0)
              (set! %shared-places '())
              (set! %seen '())
              (set! %interruptions? #f)
              (set! %time 1000000000)
              (set! %ticks-left ticks)
              (set! %signal-handler %signal-option)
              (set! %spawned (list main))
              (set! %main-thread main)
              (set! %failed '())
              (set! %uncaught (lambda (c) ((failed (%thread)) c)))         ; it would have ended the program
              (set! %report-thread-error
                (lambda (t c)           ; twice for one thread is always wrong
                  (if (or (not %errors?) (memq t %failed)) ((failed t) c) (set! %failed (cons t %failed)))))
              (set-registry-threads! %registry '())
              (%set-clock! %time)
              (set! %running
                (%new-context! #f %op:start
                               (lambda ()
                                 (%set-thread! main)
                                 (%set-dynamic! (cons (cons 'handlers (list (failed main))) saved-dynamic))
                                 (%end-thread main #t (thunk)))
                               main #f))
              (%explore %explorer)
              (%resume! (%choose!))))))
      (%explore #f)
      (let loop () (if (%made-ready) (loop)))
      (for-each (lambda (c) (if (= (%context-op c) %op:wake) (%wake (%context-object c)))) %contexts)
      (%set-thread! saved-thread)
      (%set-dynamic! saved-dynamic)
      (if (eq? outcome 'end) (%outcome) outcome))))

;; Nobody can go on.
(define %leave-threads? #f)
(define %signal-option #f)
(define %expected? #f)
(define %errors? #f)
(define %failed '())                    ; threads that an error has ended
(define (%outcome)
  (define (ended? t) (eq? (thread-waiting t) #t))
  (cond ((pair? %contexts) 'spins)
        ((not (ended? (last %spawned))) 'deadlock)
        ((and (not %leave-threads?) (not (every ended? %spawned))) 'waits)
        ((and %expected? (not (%expected? (thread-result (last %spawned))))) (list 'result (thread-result (last %spawned))))
        (else #f)))

;; What the library calls otherwise: any of n; and wait for a change.
(define (%step-any n) (%step %op:choose n 0 #f))
(define (%step-spin) (%yield) (%step %op:await #f 0 #f))

;;; ---------------------------------------------------------------- All runs

;; Options:
;;
;;     'expect f          (f result) must be true, for the value of (thunk)
;;     'ticks n           up to n times, a thread is interrupted at the end of its time slice
;;                        (default 0: only thread-interrupt! can notice)
;;     'signal f          once, or never, any thread that runs calls (f) at any step
;;     'preemptions n     no more than n; default: 0, 1, 2, then all schedules
;;     'limit n           stop after so many runs (default 1000000)
;;     'seconds n         or after so long (default 60)
;;     'errors #t         an error that ends a thread is not a failure, unless it is the first thread
;;     'leave-threads #t  threads may still be waiting at the end
;;     'schedule l        only this one, as printed by a report
;;     'quiet #t          print nothing
;;
;; Returns #t if all is well; a string that says what is wrong otherwise.
(define (check-schedules thunk . options)
  (define (option name default)
    (let loop ((l options))
      (cond ((null? l) default) ((eq? (car l) name) (cadr l)) (else (loop (cddr l))))))
  (define ticks (option 'ticks 0))
  (define only (option 'preemptions #f))
  (define quiet? (option 'quiet #f))
  (define start (%clock))
  (define until (+ start (* 1000000000 (option 'seconds 60))))
  (define limit (option 'limit 1000000))
  (define runs 0)
  (define (say . l) (if (not quiet?) (begin (apply print l) (flush-output))))
  (define (time) (string-append (number->string (quotient (- (%clock) start) 1000000)) " ms"))

  ;; All schedules with at most `bound' preemptions: 'done, 'cut if there are more, 'stopped, or the outcome of a bad one.
  (define (explore bound)
    (set! %bound bound)
    (set! %cut? #f)
    (set! %node-count 0)
    (let loop ()
      (let ((outcome (%run thunk ticks)))
        (if (not (eq? outcome 'redundant)) (set! runs (+ runs 1)))
        (cond ((and outcome (not (eq? outcome 'redundant))) (list outcome))
              ((not (%next-schedule!)) (if %cut? 'cut 'done))
              ((or (>= runs limit) (> (%clock) until)) 'stopped)
              (else (loop))))))
  (define (bad outcome)
    (let ((message (%describe-outcome outcome)))
      (if (not quiet?)
          (begin
            (print "BAD SCHEDULE, found in run " runs " (" (time) "): " message)
            (%show-schedule thunk ticks outcome)))
      message))

  (let ((saved (list %main-thread %report-thread-error (registry-threads %registry) %any %spin %uncaught)))
    (set! %expected? (option 'expect #f))
    (set! %errors? (option 'errors #f))
    (set! %leave-threads? (option 'leave-threads #f))
    (set! %signal-option (option 'signal #f))
    (set! %forced (option 'schedule '()))
    (set! %any %step-any)
    (set! %spin %step-spin)
    (let ((result
           (let loop ((bound (or only 0)))
             (let ((r (if (pair? %forced)
                          (begin (set! %bound #f) (set! %node-count 0)
                                 (let ((o (%run thunk ticks))) (set! runs 1) (if o (list o) 'done)))
                          (explore bound))))
               (cond ((pair? r) (bad (car r)))
                     ((eq? r 'done) (say "ok: all schedules, in " runs " runs (" (time) ")") #t)
                     ((eq? r 'stopped)
                      (say "ok so far: stopped after " runs " runs (" (time) ")"
                           (let ((complete (cond (only #f) (bound (- bound 1)) (else 2))))        ; the last bound we came through
                             (if (and complete (>= complete 0))
                                 (string-append "; all schedules with at most " (number->string complete) " preemptions") "")))
                      #t)
                     (only (say "ok: all schedules with at most " only " preemptions, in " runs " runs (" (time) ")") #t)
                     (else (loop (if (< bound 2) (+ bound 1) #f))))))))
      (set! %forced '())
      (set! %main-thread (car saved))
      (set! %report-thread-error (cadr saved))
      (set-registry-threads! %registry (caddr saved))
      (set! %any (cadddr saved))
      (set! %spin (list-ref saved 4))
      (set! %uncaught (list-ref saved 5))
      result)))

;;; ---------------------------------------------------------------- Reports

(define (%describe-outcome outcome)
  (cond ((eq? outcome 'deadlock) "deadlock, or a lost wake-up: nobody can go on")
        ((eq? outcome 'waits)
         (string-append "at the end, "
                        (string-join (map %label-of-thread (filter (lambda (t) (not (eq? (thread-waiting t) #t))) (reverse %spawned))) " and ")
                        " still waits"))
        ((eq? outcome 'spins) "a thread waits in a loop for something that never happens")
        ((eq? outcome 'endless) (string-append "no end after " (number->string %step-limit) " steps"))
        ((eq? outcome 'changes) "the program does not do the same thing each time: it must create all that it changes itself")
        ((eq? (car outcome) 'failed) (cadr outcome))
        ((eq? (car outcome) 'result) (string-append "wrong result: " (%brief (cadr outcome) 200)))
        (else (string-append "error in " (%label-of-thread (cadr outcome)) ": " (%outcome-text (caddr outcome))))))
(define (%outcome-text c) (condition->string c))          ; R7RS programs have another

(define (%label-of-thread t)
  (if (thread-name t) (%name->string (thread-name t)) (%object-label t)))

;; Objects get numbers as they appear: "channel 1".
(define %labels '())                    ; ((object . string) ...)
(define (%object-label x)
  (cond ((assq x %labels) => cdr)
        (else
         (let* ((type (if (record? x) (%record-ref x 0) 'vector))
                (name (symbol->string (if (record? type) (%record-ref type 1) type)))
                (n (length (filter (lambda (l) (string-prefix? name (cdr l))) %labels)))
                (label (if (and (symbol? type) (= n 0)) name (string-append name " " (number->string (+ n 1))))))
           (set! %labels (cons (cons x label) %labels))
           label))))

(define (%stack? x)                     ; what is left: a continuation
  (not (or (record? x) (procedure? x) (vector? x) (f64vector? x) (string? x) (symbol? x) (pair? x) (null? x) (boolean? x)
           (fixnum? x) (flonum? x) (char? x) (eof-object? x) (void? x))))
(define (%value->string x depth)
  (define (all l) (string-join (map (lambda (x) (%value->string x (- depth 1))) l) " "))
  (cond ((and (record? x) (thread? x)) (string-append "<" (%label-of-thread x) ">"))
        ((record? x) (string-append "<" (%object-label x) ">"))
        ((procedure? x) (let ((name (procedure-name x))) (if name (string-append "<procedure " (symbol->string name) ">") "<procedure>")))
        ((and (vector? x) (> depth 0) (< (vector-length x) 8)) (string-append "#(" (all (vector->list x)) ")"))
        ((and (pair? x) (list? x) (> depth 0) (< (length x) 8)) (string-append "(" (all x) ")"))
        ((and (pair? x) (> depth 0) (not (pair? (cdr x)))) (string-append "(" (all (list (car x))) " . " (%value->string (cdr x) 0) ")"))
        ((fixnum? x) (number->string x))
        ((eq? x (void)) "nothing")
        ((%stack? x) "a stack")
        ((or (pair? x) (vector? x)) "...")
        ((record? x) "a record")
        (else (%brief x 40))))

(define %trace? #f)
(define %trace '())                     ; the latest first
(define %trace-frames '())
;; One step: who, what, where in the source; and for a place, what was there before and after.
(define-record %line context who what place name before after at procedure)

(define (%place-value c)
  (let ((op (%context-op c)) (object (%context-object c)) (field (%context-field c)))
    (cond ((> op %op:suspend) #f)
          ((record? object) (%record-ref object field))
          ((vector? object) (if (and (fixnum? field) (< -1 field (vector-length object))) (vector-ref object field) #f))
          ((f64vector? object) (if (and (fixnum? field) (< -1 field (f64vector-length object))) (f64vector-ref object field) #f))
          ((symbol-bound? object) (symbol-value object))
          (else #f))))

(define (%place-name object field)      ; channel 1.state
  (let ((type (if (record? object) (%record-ref object 0) #f)))
    (cond ((symbol? object) (symbol->string object))
          ((or (vector? object) (f64vector? object)) (string-append (%object-label object) "[" (%brief field 20) "]"))
          ((symbol? type) (%object-label object))      ; a variable
          (else (string-append (if (thread? object) (%label-of-thread object) (%object-label object))
                               "." (symbol->string (list-ref (%record-ref type 2) (- field 1))))))))

(define (%step->string c op object old value alternative)
  (cond ((= alternative %notice) "is interrupted")
        ((= alternative %tick) "is at the end of its time slice")
        ((= alternative %signal) "handles the signal")
        ((= op %op:read) "reads")
        ((= op %op:write) "sets")
        ((= op %op:cas) (if (eq? value old) "swaps" "fails to swap"))
        ((= op %op:suspend) "saves its stack:")
        ((= op %op:poke) (string-append "pokes " (%label-of-thread object)))
        ((= op %op:sleep) (string-append "starts the timer of " (%label-of-thread object)))
        ((= op %op:cancel) (string-append "cancels the timer of " (%label-of-thread object)))
        ((= op %op:wake) (string-append "wakes " (%label-of-thread object)))
        ((= op %op:clock) "reads the clock")
        ((= op %op:await) "sees a change")
        ((= op %op:let-go) (if (%context-missed? c) "can be interrupted again: somebody has asked for it" "starts"))
        ((= op %op:run) (string-append "runs " (%label-of-thread object)))
        ((= op %op:look) (string-append "looks whether to interrupt " (%label-of-thread object) (if (procedure? (thread-pending object)) ": yes" ": no")))
        ((= op %op:private) (if (eq? object '%hold!) "holds interruptions back" "changes its dynamic state"))
        ((= op %op:choose) (string-append "chooses " (number->string alternative)))
        (else "starts")))

;; To make strings we write to a port, and whoever does that locks it, and sees to what is pending for
;; its thread: so there must be none. And the place of the program stays the last one we have seen.
(define (%tell f)
  (let ((t (%thread)) (at %at))
    (%set-thread! #f)
    (f)
    (set! %at at)
    (%set-thread! t)))

(define (%start-line! c alternative)
  (let* ((op (%context-op c)) (object (%context-object c)) (field (%context-field c)) (t (%context-thread c))
         (place? (and (<= op %op:suspend) (>= alternative 0))) (value (%place-value c))
         (new? (if (= op %op:start)
                   (begin (%label-of-thread object)
                          (set! %labels (cons (cons c (string-append "a processor for " (%label-of-thread object))) %labels)))))
         (frame (if (eq? c %running) (find (lambda (f) (not (%frame-from? f '("lib/explore.scm")))) %trace-frames) #f)))
    (set! %trace
      (cons (make-%line c
                        (cond ((= op %op:wake) "a timer")
                              ((and (not t) (assq c %labels)) => cdr)
                              ((not t) "a processor")
                              ((%context-leaving? c) (string-append (%label-of-thread t) ", on the way out"))
                              (else (%label-of-thread t)))
                        (%step->string c op object (%context-old c) value alternative)
                        (if place? (%place object field) #f) (if place? (%place-name object field) #f)
                        (%value->string value 3) #f
                        (%context-at c) (if frame (frame-name frame) #f))
            %trace))))
(define (%finish-line!)
  (if (and (pair? %trace) (not (%line-after (car %trace))))
      (set-%line-after! (car %trace) (%value->string (%place-value (%line-context (car %trace))) 3))))

(define (%line->string l)
  (string-append
   "    " (%line-what l)
   (if (%line-place l)
       (string-append " " (%line-name l)
                      (cond ((not (%line-after l)) "")
                            ((string=? (%line-before l) (%line-after l)) (string-append ": " (%line-after l)))
                            (else (string-append ": " (%line-before l) " -> " (%line-after l)))))
       "")
   (if (%line-at l) (string-append "   (" (if (%line-procedure l) (string-append (symbol->string (%line-procedure l)) ", ") "") (%line-at l) ")") "")))

;; Run the schedule that %nodes describes again, and tell what happens. Steps that concern
;; places used by one context only are left out.
(define (%show-schedule thunk ticks outcome)
  (set! %labels '())
  (set! %trace '())
  (set! %trace-frames '())
  (set! %trace? #t)
  (let* ((again (%run thunk ticks)) (lines (reverse %trace)))
    (define (shared? p)
      (let ((l (filter (lambda (l) (eq? (%line-place l) p)) lines)))
        (any (lambda (x) (not (eq? (%line-context x) (%line-context (car l))))) l)))
    (define (frames title l)
      (print title)
      (show-frames (filter (lambda (f) (not (%frame-from? f '("lib/explore.scm")))) l) stdout))
    (set! %trace? #f)
    (if (not (or (eq? again outcome) (and (pair? again) (pair? outcome) (eq? (car again) (car outcome)))))
        (print "(the second time it went another way: " again ")"))
    (let loop ((l lines) (context #f) (who #f) (left-out 0))
      (cond ((null? l) (if (> left-out 0) (print "(" left-out " steps on things that only one thread uses are not shown)")))
            ((and (%line-place (car l)) (not (shared? (%line-place (car l))))) (loop (cdr l) context who (+ left-out 1)))
            ((string=? (%line-what (car l)) "starts") (loop (cdr l) context who left-out))
            (else
             (if (not (and (eq? (%line-context (car l)) context) (string=? (%line-who (car l)) who)))
                 (print "  " (%line-who (car l)) ":"))
             (print (%line->string (car l)))
             (loop (cdr l) (%line-context (car l)) (%line-who (car l)) left-out))))
    (if (and (pair? outcome) (eq? (car outcome) 'error)) (frames "the error:" (cadddr outcome)))
    (if (symbol? outcome)
        (for-each (lambda (t)
                    (if (and (not (eq? (thread-waiting t) #t)) (pair? (thread-frames t)))
                        (frames (string-append (%label-of-thread t) " waits:") (thread-frames t))))
                  (reverse %spawned)))
    (print "to repeat it: 'schedule '" (%schedule->list))))

;; A schedule as a list: n for a step of the context number n (in order of creation), (n k) for k of them,
;; (n k a) if they are not ordinary steps, but alternative a.
(define (%schedule->list)
  (let loop ((i (- %step-count 1)) (l '()))
    (if (< i 0)
        (map (lambda (x) (cond ((not (= (caddr x) 0)) x) ((= (cadr x) 1) (car x)) (else (list (car x) (cadr x))))) l)
        (let ((n (%context-index (vector-ref %step-contexts i))) (a (%node-alternative (vector-ref %nodes i))))
          (loop (- i 1)
                (if (and (pair? l) (= (caar l) n) (= (caddr (car l)) a))
                    (cons (list n (+ 1 (cadar l)) a) (cdr l))
                    (cons (list n 1 a) l)))))))
(define %forced '())                    ; what remains of a schedule given like this
(define (%forced-choice!)               ; (id . alternative) of the next step
  (let* ((x (car %forced)) (x (if (pair? x) x (list x 1))) (a (if (pair? (cddr x)) (caddr x) 0))
         (c (find (lambda (c) (= (%context-index c) (car x))) %contexts)))
    (set! %forced (if (= (cadr x) 1) (cdr %forced) (cons (cons (car x) (cons (- (cadr x) 1) (cddr x))) (cdr %forced))))
    (if (not c) (%leave! 'changes))
    (cons (%context-id c) a)))
