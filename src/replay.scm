;; tower record, tower replay, tower debug --replay
;;
;; Record a run of a program, do the same again, and look at any moment of it. The work
;; is done by the runtime (runtime/c/replay.c), if it was compiled with -DREPLAY: then
;; there is an exact time, the number of space tests the program has passed. Here are
;; the commands of the debugger.
;;
;; When the program stops, we are in a copy of the process that is thrown away
;; afterwards. So whatever one does here does not disturb the run: going on, or
;; back, is done by another copy, which starts from a checkpoint.

(define-macro (replay operation . arguments)
  (let ((all '(can open-record open-log start arrive go-live time message text go local-is search-local search-place place)))
    `(%replay ,(list-index (lambda (x) (eq? x operation)) all)
              ,(if (pair? arguments) (car arguments) #f)
              ,(if (and (pair? arguments) (pair? (cdr arguments))) (cadr arguments) #f))))

(define (replay-error . text)
  (for-each (lambda (s) (display s stderr)) (append text '("\n")))
  (%exit 71))

(define (check-can-replay)
  (if (not (replay can)) (replay-error "this tower-compiler cannot record: use bin/tower")))

;; Start the time of the run, just before the program. After this, all of them do the same.
(define (start-run debug?) (current-thread) (replay start debug? stopped-at-test))

;; The log starts with: the language (bin/tower looks for it there), the program, its arguments, and a number made from the C code.
(define (recorder run)
  (lambda (log seed+program)
    (let ((path (cadr seed+program)) (arguments (cddr seed+program)) (seed (string->number (car seed+program))))
      (check-can-replay)
      (set! recorded? #t)
      (set! on-start
        (lambda ()
          (let ((text (with-output-to-string (lambda () (write (list compiler-language path arguments native-code-hash %at-terminal? always-safe?))))))
            (if (not (replay open-record (cons log text) seed)) (replay-error "cannot write the log " log)))
          (start-run #f)))
      (run path arguments))))

(define (replayer run debug?)
  (lambda (log ignored)
    (check-can-replay)
    (set! recorded? #t)                  ; the code must be the same
    (let ((text (replay open-log log)))
      (if (not text) (replay-error log " is not a log made by tower record"))
      (match (car (read-from-string text))
        ((language path arguments hash terminal? safe?)
         (set! always-safe? safe?)
         (set! compiler-language language)       ;; so that it is compiled as it was then
         (set! on-start
           (lambda ()
             (if (not (= hash native-code-hash))
                 (replay-error "the program, or the compiler, has changed since " log " was recorded"))
             (set! %at-terminal? terminal?)          ; output was shown at once, or was not
             (if debug? (prepare-replay!))
             (start-run debug?)))
         (run path arguments))))))

;; ---- The debugger ----------------------------------------------------------------------------

(define stopped-stack #f)                ; the continuation where the program stopped
(define stopped-for-good? #f)            ; it does not go on after this
(define stopped-status 70)

;; The levels are those of repl.scm and debugger.scm, but not what makes `tower debug' compile
;; programs in another way: this has to be the code that was recorded.
(define (prepare-replay!)
  (let ((us (current-thread)))
    (prepare-debugger!)
    (set! %uncaught
      (lambda (c)
        (stop!)
        (set! stopped-for-good? #t)
        (tell-message)
        (print "at time " (replay time))
        (error-level c)))
    (%on-signal 0 (lambda (n) (thread-interrupt! us stopped-at-test)))))

(define (leave-debugger x) (flush-output stdout) (%exit stopped-status))

;; The program has stopped: from now on, we use the real system. Returns the reason, or
;; #f if it shall not stop here.
(define (stop!)
  (let ((why (replay arrive)))
    (when why
      ;; Should it be in the middle of some output: nobody else will finish that.
      (set-mutex-state! (output-port-mutex stdout) #f)
      (set-mutex-state! (output-port-mutex stderr) #f)
      (flush-output stdout)
      (replay go-live)
      (set! source-file "typed")
      (set! %main-thread (current-thread))      ; for the levels: `,q' shall not only end this thread
      (set! main-place (make-place 1 leave-debugger))
      (set! replay-command time-command)
      (let ((typed (replay text #f 0)))
        (set! repl-input (%make-input "stdin" 0 (string-append typed (make-string 4096 0)) (string-length typed))))
      (input-changed)
      (call/cc (lambda (k) (set! stopped-stack k))))
    why))

;; Called by the runtime: at a test for space, on top of what the program was doing; or
;; instead of ending the program.
(define (stopped-at-test . why)
  (let ((why (stop!)))
    (if why
        (with-output-to stdout
          (lambda ()
            (let ((at (string-append "at time " (number->string (replay time)))))
              (define (level text frames) (enter-level text frames frames #f #f))
              (define (frames) (drop-our-frames (error-frames stopped-stack)))
              (case why
                ((1) (set! stopped-for-good? #t)
                     (set! stopped-status (replay time #t))
                     (level (string-append "the program has ended with status " (number->string stopped-status) ", " at) '()))
                ((2) (set! stopped-for-good? #t) (level (string-append at ", the end of the log") (frames)))
                (else (tell-message) (level at (frames))))))))))

(define (drop-our-frames l)
  (if (and (pair? l) (%frame-from? (car l) '("src/replay.scm" "src/repl.scm"))) (drop-our-frames (cdr l)) l))

;; What came out of the search that brought us here?
(define (tell-message)
  (let ((message (replay message)) (what (replay text #f 1)))
    (case message
      ((1) (print "there is nothing before"))
      ((2) (if (string=? what "") #f (print what " got this value here:")))
      ((3) (print what " has had this value since the start of the program"))
      ((4) (print what " is still " (%brief (place-value) 60) " here; it changes right after this:"))
      ((5) (print what ": the object that holds it is made right after this:"))
      ((6) (print "this is the first step of the program"))
      ((8) (print "there are too many objects like this one: I cannot follow it"))
      ((7) (print what " is not defined yet; it is right after this:")))))
(define (place-value) (replay place))

(define (go! operation a b what)
  (let ((port repl-input))
    (replay text (substring (input-port-buffer port) (input-port-pos port) (input-port-end port)) 0)
    (replay text what 1)
    (flush-output stdout)
    (%replay operation a b)))

(define replay-help "
  The program was recorded, and can be seen at any time of its run:

  ,go                 go on, to the next error or the end
  ,back n             go back n steps of the program: calls, returns, times around a loop
  ,step n             go on for n steps
  ,to time            go to this time
  ,when x             go to where the variable x of the selected frame, or the global x,
                      got the value it has
  ,when (f e)         the same for a field of a record, (vector-ref e i), (car e), (cdr e)

  What you change here is forgotten then.
")

;; The commands that are different here. Breakpoints and traces are advice, which would be another run; and
;; ,go is done by another copy, which does not have them. True if this was one.
(define (time-command name selected argument value)
  (case name
    ((go) (if stopped-for-good? (print "this is the end of the run") (go! 9 0 #f "")) #t)
    ((return) (print "this program was recorded: it did not get another value here") #t)
    ((break unbreak next trace untrace)
     (read-line repl-input)
     (print "not for a recorded program: that would be another run. Try ,when ,to ,back and ,step")
     #t)
    ((back) (go! 9 (- (steps (argument))) #f "") #t)
    ((step) (if stopped-for-good? (print "this is the end of the run") (go! 9 (steps (argument)) #f "")) #t)
    ((to) (go! 9 (steps (argument)) #t "") #t)
    ((when) (go-when (argument) selected value) #t)
    ((help h) (write-string replay-help) #f)
    (else #f)))
(define (steps n) (if (and (fixnum? n) (> n 0)) n 1))

(define (go-when x selected value)
  (define (place! object i) (go! 12 object i (%brief x 60)))
  (match x
    (('vector-ref v i) (place! (value v) (value i)))
    (('car e) (place! (check-arg pair? (value e) 'car) 0))
    (('cdr e) (place! (check-arg pair? (value e) 'cdr) 1))
    ((accessor e)
     (let* ((r (value e)) (i (and (record? r) (field-number (value accessor) r))))
       (if i (place! r i) (print "I can follow fields of records, elements of vectors, car and cdr"))))
    ((? symbol?)
     (let ((local (and selected (assq x (frame-variables selected)))))
       (cond (local
              (let ((cell (replay local-is (frame-place selected) x)))
                (if cell (place! cell 0) (go! 11 #f #f (symbol->string x)))))
             ((symbol-bound? x) (place! x 0))
             (else (print x " is not a variable here")))))
    (_ (print "I can follow variables and fields"))))

;; Which field does this procedure read? In R7RS its name says nothing. So ask it, with a record of the same type that has another
;; value in each field: what it returns is one of them. (We are in a process that is thrown away, whatever it does.)
(define (field-number accessor r)
  (let* ((type (%record-ref r 0)) (n (length (%record-ref type 2))))
    (define probe (%make-record type n))
    (define marks (map (lambda (i) (list i)) (iota n)))
    (for-each (lambda (mark) (%record-set! probe (+ 1 (car mark)) mark)) marks)
    (let ((mark (try (lambda () (accessor probe)) (lambda (c) #f))))
      (and (memq mark marks) (+ 1 (car mark))))))

;; Where the selected frame is on the stack: (continuation . word). Frames do not know,
;; so look for one of the same procedure; there may be several, in the same order.
(define (frame-place selected)
  (define (same l) (filter (lambda (f) (eq? (frame-info f) (frame-info selected))) l))
  (define (position x l) (if (eq? x (car l)) 0 (+ 1 (position x (cdr l)))))
  (define (places k i)
    (let ((f (%stack-frame k i)))
      (cond ((not f) '())
            ((eq? (outermost (vector-ref f 0)) (frame-info selected)) (cons (cons k i) (places (vector-ref f 3) (vector-ref f 2))))
            (else (places (vector-ref f 3) (vector-ref f 2))))))
  (list-ref (places (vector-ref (%closure-parts stopped-stack) 1) 0)
            (position selected (same repl-frames))))
