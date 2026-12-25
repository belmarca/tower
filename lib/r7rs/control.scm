;;; control.scm -- multiple values, dynamic-wind, exceptions, parameters, promises.

;;; ---------------------------------------------------------------- Multiple values

;; As in lib/base.scm.
(define (r7:values . l) (%list->values l))
(define (r7:call-with-values producer consumer) (call-with-values producer consumer))

;;; ---------------------------------------------------------------- Continuations

;; The calls to dynamic-wind that we are inside of, innermost first, each as a
;; vector #(before after dynamic-state). The list is a dynamic binding, like
;; handlers and parameters, but its key is #t: only_bindings in runtime/c/control.c looks for it. The state is that of the call to dynamic-wind: in
;; it, `before' and `after' are to be run.
(define (%winds) (%winds-in (%dynamic)))
(define (%winds-in state) (let ((b (assq #t state))) (if b (cdr b) '())))

;; Both run whole, and `after' runs if `before' has: errors that other threads send have to wait
;; (see lib/interrupt.scm). This may become a part of a procedure of the program, whose backtraces do not
;; show variables like %late.
(define (r7:dynamic-wind before thunk after)
  (let* ((%outside (%dynamic)) (%late (cons (%thread) '())) (%cleaning-up (cons %late %outside)))
    (%set-dynamic! %cleaning-up)        ; as %clean-up, but with one binding for both
    (before)
    (%set-dynamic! (%inside (cons (vector before after %outside) (%winds))))
    (if (pair? (cdr %late)) (%raise-late! %late))
    (let ((result (thunk)))
      (%set-dynamic! %cleaning-up)
      (after)
      (%set-dynamic! %outside)
      (if (pair? (cdr %late)) (%raise-late! %late))
      result)))
(define (%inside winds) (cons (cons #t winds) (vector-ref (car winds) 2)))

;; The winds are part of the dynamic state. If that is still the same, and there is one value, as is usual, the
;; runtime goes to k by itself. Otherwise it calls this, state being that in which k was made. If the compiler has
;; made a jump of k (analyze-exit in src/lower.scm), k is #f, and the jump comes after this.
(define (%go-to k values state)
  (%rewind! (%winds) (%winds-in state))
  (%set-dynamic! state)
  (let ((value (%list->values values))) (if k (k value) value)))
(define (r7:call/cc f) (%call/cc-or f %go-to))
(define (r7:call-with-current-continuation f) (r7:call/cc f))

;; Leave the winds of `from' that are not in `to', innermost first, then enter
;; those of `to' that are not in `from', outermost first. Both lists share a tail.
(define (%rewind! from to)
  (define (tail? l of) (or (eq? l of) (and (pair? of) (tail? l (cdr of)))))
  (define (drop l n) (if (> n 0) (drop (cdr l) (- n 1)) l))
  (define (common a b) (if (eq? a b) a (common (cdr a) (cdr b))))
  (define (leave l shared)
    (when (not (eq? l shared))
      (let ((outside (vector-ref (car l) 2))) (%clean-up outside (vector-ref (car l) 1) outside))
      (leave (cdr l) shared)))
  (define (enter l shared)
    (when (not (eq? l shared))
      (enter (cdr l) shared)
      (%clean-up (vector-ref (car l) 2) (vector-ref (car l) 0) (%inside l))))
  (cond ((tail? to from) (leave from to))        ; the usual case: only out, or not at all
        (else
         (let* ((excess (- (length from) (length to)))
                (shared (common (drop from excess) (drop to (- excess)))))
           (leave from shared)
           (enter to shared)))))

;;; ---------------------------------------------------------------- Exceptions

;; The handlers are those of the core (lib/errors.scm). The core's `raise' is
;; raise-continuable: it returns what the handler returns.
(define (r7:with-exception-handler handler thunk)
  (with-handler (%procedure handler 'with-exception-handler) thunk))
(define (r7:raise-continuable x) (raise x))

(define (r7:raise x)
  (let ((result (raise x)))
    (if (and %returned (eq? x %returned)) result
        ;; The handler returned: that is an error, for the handlers outside of it.
        (%with-binding 'handlers (cdr (%handlers))
          (lambda () (r7:raise (make-condition 'returned "handler returned from raise:" (list x))))))))
(define %returned #f)                    ; what the debugger lets us return from: ,return in src/repl.scm

(define (r7:error message . irritants) (r7:raise (make-condition 'error message irritants)))
(define (%only-for-syntax . arguments)   ; see `at-run-time' in src/r7rs-compile.scm
  (error "syntax objects exist only while a program is expanded: in transformers, and in define-for-syntax"))

(define (r7:error-object? x) (condition? x))
(define (r7:error-object-message c)
  (let ((message (if (condition? c) (condition-message c) (%wrong 'error-object-message "not an error object" c))))
    (if (string? message) (utf8->text message) message))) ; core strings are from the core's errors
(define (r7:error-object-irritants c)
  (if (condition? c) (condition-irritants c) (%wrong 'error-object-irritants "not an error object" c)))
(define (r7:read-error? x) (and (condition? x) (eq? (condition-kind x) 'read)))
(define (r7:file-error? x) (and (condition? x) (eq? (condition-kind x) 'file)))

;; (guard (e clause ...) body ...) is (%guard (lambda () body ...)
;; (lambda (e reraise) (cond clause ... (else (reraise))))). The clauses run in the
;; dynamic state of the guard; to raise again, we go back to that of the raise.
(define (%guard body handle) ((r7:call/cc (lambda (k) (%guarded k body handle)))))
;; `%guard' becomes a part of each procedure that has a guard, as the optimizer sees that it calls a lambda it is given.
;; So all that need not be there is here, or each guard would have 4 KB of C more, for 12 instructions less.
(define (%guarded k body handle)
  (let ((result
         (with-handler
          (lambda (x)
            ((r7:call/cc
              (lambda (return)
                (k (lambda ()
                     (handle x (lambda () (return (lambda () (raise x)))))))))))
          body)))
    (lambda () result)))

(define %hidden-prefixes '("main:" "r7:" "exact:")) ; for the names of variables: see src/r7rs-compile.scm

;; What happens to an exception that nobody handles.
(define (r7:uncaught x)
  (set! %uncaught (lambda (x) (%exit 70)))    ; if reporting fails too
  (let ((frames (%whole-stack x (%without-control (call/cc error-frames)))))
    (%end-with-error (lambda () (r7:report x) (show-frames frames stderr)))))

(define (%without-control frames) (filter (lambda (f) (not (%frame-from? f '("lib/control.scm")))) frames))
(define (r7:report x) (write-string (string-append "error: " (%exception->string x) "\n") stderr))

(define (%exception->string x)          ; of the core
  (let ((port (open-output-string)))
    (cond ((condition? x)
           (%write-datum (r7:error-object-message x) port #f)
           (for-each (lambda (i) (write-char #\space port) (%write-datum i port #t)) (%irritants-to-show x)))
          (else (write-string "uncaught exception: " port) (%write-datum x port #t)))
    (get-output-string port)))

;;; ---------------------------------------------------------------- Parameters

(define (r7:make-parameter value . converter) (apply make-parameter value converter))

(define (%parameterize-one parameter value thunk) (%with-binding parameter (parameter %convert value) thunk))
;; bindings: ((parameter . value) ...)
(define (%parameterize bindings thunk)
  (let ((saved (%dynamic))
        (new (map (lambda (b) (cons (car b) ((car b) %convert (cdr b)))) bindings)))
    (%set-dynamic! (append new saved))
    (let ((result (thunk)))
      (%set-dynamic! saved)
      result)))

;;; ---------------------------------------------------------------- Promises

;; A promise has a box, which promises that depend on each other come to share, as
;; in the report. In the box is a pair (done? . value or thunk), never changed but
;; replaced, in one step: so several threads can force the same promise. If they
;; do so at the same time, each may compute the value; the first one counts.
(define-record promise box)
(define-record promise-box state)

(define (%new-promise done? x) (make-promise (make-promise-box (cons done? x))))
(define (%delay-force thunk) (%new-promise #f thunk))
(define (%eager value) (%new-promise #t value))
(define (r7:make-promise x) (if (promise? x) x (%eager x)))
(define (r7:promise? x) (promise? x))

(define (r7:force p)
  (if (not (promise? p))
      p
      (let loop ()
        (let ((state (promise-box-state (promise-box p))))
          (if (car state)
              (cdr state)
              (let ((next ((cdr state))) (box (promise-box p)))
                ;; Unless the thunk has forced p itself, or another thread has:
                (if (%record-cas! box 1 state (promise-box-state (promise-box next)))
                    (set-promise-box! next box))
                (loop)))))))
