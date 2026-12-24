;;; errors.scm -- conditions, handlers, and the %trap entry point.
;;;
;;; The handlers in force are a list, innermost first, kept in the dynamic state
;;; (see dynamic.scm): so each thread has its own, and continuations restore
;;; them. A handler is called at the point of the error, on top of its stack,
;;; and with only the handlers outside of it in force. If it returns, so does
;;; the call to `error' or `raise'; but errors in primitives cannot be resumed.
;;; To unwind the stack instead is the business of `try'.

(define-record condition
  kind          ; error (from `error'), read (syntax error), overflow, memory, unbound,
                ; call, arity; or the name of the primitive that failed
  message       ; a string
  irritants)    ; list of objects

(define (%handlers) (%dynamic-ref 'handlers '()))

;;; ---------------------------------------------------------------- Signalling

;; Pass any object, usually a condition, to the innermost handler.
(define (raise c)
  (let ((handlers (%handlers)))
    (if (null? handlers)
        (%uncaught c)
        (%with-binding 'handlers (cdr handlers) (lambda () ((car handlers) c))))))

(define (error message . irritants)
  (raise (make-condition 'error message irritants)))

;; Called by the implementation when a primitive fails. Does not return: compiled
;; code has nowhere to put another result. If the handler does return, that is an
;; error too, for the handlers outside of it.
(define (%trap op a b)
  (if (and (eq? op 'deadlock) (not a) (%report-deadlock)) (%schedule))
  (%signal-trap op a b)
  (let ((outer (if (pair? (%handlers)) (cdr (%handlers)) '()))
        (c (make-condition 'returned "handler returned from an error in" (list op))))
    (%with-binding 'handlers outer (lambda () (raise c)))
    (%uncaught c)))

(define (%signal-trap op a b)
  (define (signal message . irritants) (raise (make-condition op message irritants)))
  (case op
    ((overflow) (if b (signal "fixnum overflow:" a b) (signal "fixnum overflow:" a)))      ; or (- a)
    ((unbound) (signal "unbound variable:" a))
    ((memory) (if a (signal "out of memory: no room for an object of so many MB:" a) (signal "out of memory")))
    ((call) (signal "not a procedure:" a))
    ((deadlock)
     (if (not a) (show-threads stderr))
     (signal "deadlock: all threads are waiting for each other"))
    ((arity) (signal "wrong number of arguments:" a b))
    ((host-argument host-null host-overflow) (raise (%host-condition op a b)))
    ((host-depth) (signal "too many host calls inside of each other"))
    ((callback-over) (signal "the callback this continuation belongs to has ended"))
    (else
     (let ((message (string-append (symbol-name op) ": bad argument:")))
       ;; b is #f for operations with one operand.
       (if b (signal message a b) (signal message a))))))

;;; ---------------------------------------------------------------- Handling

(define (with-handler handler thunk)
  (%with-binding 'handlers (cons handler (%handlers)) thunk))

;; The value of (thunk) or, if it signals c, of (handler c), called after
;; unwinding to here. The continuation receives what remains to be done, as a
;; thunk: so the handler runs outside of the `call/cc', in tail position.
(define (try thunk handler)
  ((call/cc
    (lambda (k)
      (let ((value (with-handler (lambda (c) (k (lambda () (handler c)))) thunk)))
        (lambda () value))))))

;;; ---------------------------------------------------------------- Reporting

;; One line of bounded size, whatever the irritants: "message irritant ...".
(define (condition->string c)
  (let ((port (open-output-string)))
    (cond ((condition? c)
           (display (condition-message c) port)
           (for-each (lambda (x) (write-char #\space port) (write-limited x port 4 12))
                     (condition-irritants c)))
          (else (write-limited c port 4 12)))
    (get-output-string port)))

;; What to do with a condition that no handler takes. A program can replace it,
;; say to enter a debugger: the stack is still that of the error.
(define (%uncaught c)
  ;; Should something fail that is not in a `try', leave without another attempt.
  (set! %uncaught (lambda (c) (%exit 70)))
  (let ((frames (%whole-stack c (call/cc error-frames))))
    (%end-with-error (lambda () (%report-error "error: " c frames)))))

;; Files are to be complete, even if nobody can read the report.
(define (%end-with-error report)
  (define (attempt f) (try f (lambda (c) #f)))
  (attempt (lambda () (flush-output stdout)))
  (attempt report)
  (%flush-files (lambda (port)
                  (try (lambda () (flush-output port))
                       (lambda (c) (attempt (lambda () (%report-error "error: " c '())))))))
  (%exit 70))

;; In one piece, as other threads may be doing the same. What fails is left out.
(define (%report-error title c frames)
  (define (text thunk) (try thunk (lambda (c) "")))
  (write-string (string-append title (text (lambda () (condition->string c))) "\n"
                               (text (lambda () (with-output-to-string (lambda () (show-frames frames (current-output)))))))
                stderr))
