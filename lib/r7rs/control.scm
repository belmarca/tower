;;; control.scm -- multiple values, dynamic-wind, exceptions, parameters, promises.

;;; ---------------------------------------------------------------- Multiple values

;; Several values, or none, travel as one: a record that call-with-values opens.
(define-record multiple values)

(define (r7:values . l) (%list->values l))
(define (%list->values l) (if (and (pair? l) (null? (cdr l))) (car l) (make-multiple l)))
(define (%values->list x) (if (multiple? x) (multiple-values x) (list x)))

(define (r7:call-with-values producer consumer)
  (let ((x (producer)))
    (if (multiple? x) (apply consumer (multiple-values x)) (consumer x))))

;;; ---------------------------------------------------------------- Continuations

;; The calls to dynamic-wind that we are inside of, innermost first, each as a
;; vector #(before after dynamic-state). The list is a dynamic binding, like
;; handlers and parameters. The state is that of the call to dynamic-wind: in
;; it, `before' and `after' are to be run.
(define (%winds) (%dynamic-ref 'winds '()))

(define (r7:dynamic-wind before thunk after)
  (before)
  (let ((result (%with-binding 'winds (cons (vector before after (%dynamic)) (%winds)) thunk)))
    (after)
    result))

(define (r7:call/cc f)
  (call/cc
   (lambda (k)
     (let ((winds (%winds)))
       (f (lambda l
            (%rewind! (%winds) winds)
            (k (%list->values l))))))))
(define (r7:call-with-current-continuation f) (r7:call/cc f))

;; Leave the winds of `from' that are not in `to', innermost first, then enter
;; those of `to' that are not in `from', outermost first. Both lists share a tail.
(define (%rewind! from to)
  (define (run wind i)
    (%set-dynamic! (vector-ref wind 2))
    ((vector-ref wind i)))
  (define (drop l n) (if (> n 0) (drop (cdr l) (- n 1)) l))
  (define (common a b) (if (eq? a b) a (common (cdr a) (cdr b))))
  (if (not (eq? from to))
      (let* ((excess (- (length from) (length to)))
             (shared (common (drop from excess) (drop to (- excess)))))
        (let leave ((l from))
          (when (not (eq? l shared)) (run (car l) 1) (leave (cdr l))))
        (let enter ((l to))
          (when (not (eq? l shared)) (enter (cdr l)) (run (car l) 0))))))

;;; ---------------------------------------------------------------- Exceptions

;; The handlers are those of the core (lib/errors.scm). The core's `raise' is
;; raise-continuable: it returns what the handler returns.
(define (r7:with-exception-handler handler thunk)
  (with-handler (check-arg procedure? handler 'with-exception-handler) thunk))
(define (r7:raise-continuable x) (raise x))

(define (r7:raise x)
  (let ((result (raise x)))
    (if (and %returned (eq? x %returned)) result
        ;; The handler returned: that is an error, for the handlers outside of it.
        (%with-binding 'handlers (cdr (%handlers))
          (lambda () (r7:raise (make-condition 'returned "handler returned from raise:" (list x))))))))
(define %returned #f)                    ; what the debugger lets us return from: ,return in src/repl.scm

(define (r7:error message . irritants) (r7:raise (make-condition 'error message irritants)))

(define (r7:error-object? x) (condition? x))
(define (r7:error-object-message c)
  (let ((message (condition-message c)))
    (if (string? message) (utf8->text message) message))) ; core strings are from the core's errors
(define (r7:error-object-irritants c) (condition-irritants c))
(define (r7:read-error? x) (and (condition? x) (eq? (condition-kind x) 'read)))
(define (r7:file-error? x) (and (condition? x) (eq? (condition-kind x) 'file)))

;; (guard (e clause ...) body ...) is (%guard (lambda () body ...)
;; (lambda (e reraise) (cond clause ... (else (reraise))))). The clauses run in the
;; dynamic state of the guard; to raise again, we go back to that of the raise.
(define (%guard body handle)
  ((r7:call/cc
    (lambda (leave)
      (let ((result
             (with-handler
              (lambda (x)
                ((r7:call/cc
                  (lambda (return)
                    (leave (lambda ()
                             (handle x (lambda () (return (lambda () (raise x)))))))))))
              body)))
        (lambda () result))))))

(set! %hidden-prefixes '("main:"))       ; for the names of variables: see src/r7rs-compile.scm

;; What happens to an exception that nobody handles.
(define (r7:uncaught x)
  (set! %uncaught (lambda (x) (%exit 70)))    ; if reporting fails too
  (flush-output stdout)
  (r7:report x)
  (show-frames (%whole-stack x (%without-control (call/cc error-frames))) stderr)
  (%flush-files-anyway)
  (%exit 70))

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
