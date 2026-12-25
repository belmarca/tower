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
    ((unbound) (signal "unbound variable:" (%without-prefix a)))
    ((memory) (if a (signal "out of memory: no room for an object of so many MB:" a) (signal "out of memory")))
    ((call) (signal "not a procedure:" a))
    ((deadlock)
     (if (not a) (show-threads stderr))
     (signal "deadlock: all threads are waiting for each other"))
    ((arity) (signal (%arity-message a b) a b))
    ((host-argument host-null host-overflow) (raise (%host-condition op a b)))
    ((host-depth) (signal "too many host calls inside of each other"))
    ((%need-flonum)                     ; see flonum-call? in src/improve.scm
     (signal (string-append (symbol-name b) ": a complex number where the compiler expected a flonum; import (scheme complex) to allow this:") a))
    ((callback-over) (signal "the callback this continuation belongs to has ended"))
    (else
     (let ((message (%what-is-wrong op a b)))
       ;; b is #f for operations with one operand; but it may also be the second one.
       (if (or b (case op
                   ((+ - * / = < > <= >=) (%number? a))
                   ((quotient remainder bitwise-and bitwise-or bitwise-xor) (%whole? a))
                   ((string=? vector-ref vector-set! byte-ref byte-set! shift-left shift-right wrap+ wrap- wrap*) #t)
                   (else #f)))
           (signal message a b)
           (signal message a))))))

;; Global variables of a program may have a prefix that keeps them apart from the library's.
(define %hidden-prefixes '("run:" "program:"))       ; see src/run.scm and compile.scm; and lib/r7rs/control.scm
(define (%without-prefix name)
  (let* ((s (symbol-name name)) (prefix (find (lambda (p) (string-prefix? p s)) %hidden-prefixes)))
    (if prefix (string->symbol (substring s (string-length prefix) (string-length s))) name)))

;; Also those of lib/exact.scm, which not every program has.
(define (%whole? x) (or (fixnum? x) (bignum? x)))
(define (%number? x) (or (%whole? x) (flonum? x) (ratio? x)))

;; What a primitive has to say about its operands. Two of them are known to programs by other
;; names, for which the library has procedures; and what is left of these after inlining is only the
;; primitive. The operations on exact numbers check one operand after the other.
(define (%what-is-wrong op a b)
  (define (says . parts) (string-append* (append (list (symbol-name op) ": ") parts (list ":"))))
  (define (not-a what) (says "not " what))
  (define (index what ok?)
    (cond ((not ok?) (not-a what))
          ((not (fixnum? b)) (says "not an index"))
          ((or (< b 0) (>= b (if (vector? a) (vector-length a) (string-length a)))) (says "index out of range"))
          (else (says "not a byte, for this place"))))
  (define (both ok? what otherwise) (says (if (and (ok? a) (ok? b)) otherwise (string-append "not both " what))))
  (case op
    ((car cdr set-car! set-cdr!) (not-a "a pair"))
    ((length append reverse map for-each append-map filter fold-left fold-right sort list->vector)
     (not-a "a list"))
    ((apply) (says "the last argument is not a list"))
    ((vector-ref vector-set!) (index "a vector" (vector? a)))
    ((byte-ref) (set! op 'string-ref/byte-ref) (index "a string" (string? a)))
    ((byte-set!) (set! op 'string-set!/byte-set!) (index "a string" (string? a)))
    ((symbol-name) (set! op 'symbol->string/symbol-name) (not-a "a symbol"))
    ((symbol-value set-symbol-value! symbol-bound? symbol-hash) (not-a "a symbol"))
    ((string-length string-hash) (not-a "a string"))
    ((string=?) (not-a "both strings"))
    ((vector-length) (not-a "a vector"))
    ((char->integer) (not-a "a character"))
    ((integer->char) (not-a "the number of a character"))
    ((+ - * / = < > <= >=)
     (cond ((and (not b) (not (%number? a))) (not-a "a number"))
           ((and (eq? op '/) (eq? b 0) (%number? a)) (says "division by zero"))
           (else (both %number? "numbers" "not both fixnums or flonums"))))
    ((quotient remainder modulo floor-quotient)
     (cond ((and (not b) (not (%whole? a))) (not-a "an integer"))
           ((and (eq? b 0) (%whole? a)) (says "division by zero"))
           (else (not-a "both fixnums"))))
    ((bitwise-and bitwise-or bitwise-xor) (not-a (if (or b (%whole? a)) "both fixnums" "an integer")))
    ((wrap+ wrap- wrap*) (not-a "both fixnums"))
    ((expt)
     (cond ((not (%number? a)) (not-a "a number"))
           ((eq? a 0) (says "division by zero"))
           (else (says "the result is too large"))))
    ((max min abs exact inexact exact->inexact inexact->exact exact? inexact? finite? infinite? nan? floor ceiling
      round truncate numerator denominator)
     (not-a (if (%number? a) "possible for this number" "a number")))
    ((number->string) (not-a (if (%number? a) "possible with this radix" "a number")))
    ((string->number) (not-a (if (string? a) "possible with this radix" "a string")))
    ((gcd lcm odd? even? bitwise-not integer-length bit-count arithmetic-shift bit-set? exact-integer-sqrt)
     (not-a (if (%whole? a) "possible for this number" "an integer")))
    ((shift-left shift-right) (both fixnum? "fixnums" "cannot shift by so many bits"))
    (else (says "bad argument"))))

(define (%arity-message f got)
  (define (required p n) (if (pair? p) (required (cdr p) (+ n 1)) n))
  (define (last-part p) (if (pair? p) (last-part (cdr p)) p))
  (let ((p (procedure-parameters f)) (port (open-output-string)))
    (define (put s) (write-string s port))
    (put "wrong number of arguments: ")
    (put (procedure->string f))
    (when (%description f)
      (let ((n (required p 0)))
        (put " takes ")
        (if (not (null? (last-part p))) (put "at least "))
        (put (number->string n))
        (put (if (= n 1) " argument" " arguments"))
        (if (not (null? p)) (begin (put " ") (write-limited p port 4 12)))
        (put ",")))
    (put " got ")
    (put (number->string got))
    (get-output-string port)))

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

;; The value of (thunk). If an error leaves it, call (f) before anything else happens: see `%clean-up' in
;; interrupt.scm. This is done on top of the stack that failed. The handler is also the one outside
;; of itself: so an error that comes before it cleans up starts it again.
(define (%on-error thunk f)
  (let ((outside (%dynamic)))
    ((call/cc
      (lambda (k)
        (let ((handlers (list (lambda (c) (%clean-up outside f outside) (k (lambda () (raise c)))))))
          (set-cdr! handlers handlers)
          (let ((value (%with-binding 'handlers handlers thunk))) (lambda () value))))))))

;; The value of (thunk). When it has one, or an error leaves it, call (f), once and whole. An error that
;; another thread sends may come just before (thunk).
(define (with-cleanup thunk f)
  (let ((outside (%dynamic)))
    (%on-error (lambda () (let ((value (thunk))) (%clean-up outside f outside) value)) f)))

;;; ---------------------------------------------------------------- Reporting

;; One line of bounded size, whatever the irritants: "message irritant ...".
(define (condition->string c)
  (let ((port (open-output-string)))
    (cond ((condition? c)
           (display (condition-message c) port)
           (for-each (lambda (x) (write-char #\space port) (write-limited x port 4 12))
                     (%irritants-to-show c)))
          (else (write-limited c port 4 12)))
    (get-output-string port)))

;; Some are part of the message already.
(define (%irritants-to-show c) (if (eq? (condition-kind c) 'arity) '() (condition-irritants c)))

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
  (write-string (string-append title (%if-possible (lambda () (condition->string c))) "\n" (%frames->string frames)) stderr))
(define (%frames->string frames)
  (%if-possible (lambda () (with-output-to-string (lambda () (show-frames frames (current-output)))))))
(define (%if-possible thunk) (try thunk (lambda (c) "")))
