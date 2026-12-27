;;; advice.scm -- change what a call of a global procedure does, while the program runs.
;;;
;;; (advise 'f g) makes (f x ...) mean (g next x ...), where next is the procedure that
;;; f was. So g can look at the arguments and the result, change them, call next not at
;;; all or several times, or in tail position. Traces and breakpoints are made of it.
;;;
;;; It works by giving the global variable another value. So it reaches the calls that
;;; look at the variable: all those in evaluated code, and in compiled code those of
;;; procedures from elsewhere. Where a compiled procedure calls one that was compiled
;;; together with it, the call goes there directly, or the callee was inlined: nobody
;;; notices. In particular, calls within the library are never affected, which is why
;;; one can trace `map' or `write-string' without harm. For `tower debug', the
;;; program is compiled such that all calls of its procedures look at the variable.
;;;
;;; This file has a name of its own so that backtraces can leave out its frames.

(define-record %advised
  name
  original                              ; the procedure without advice
  wrapper                               ; the value of the variable now
  layers)                               ; ((key . g) ...), the first one gets the call first

(define %advice-table (make-table))     ; name -> %advised

(define (%advice-wrapper a)
  (define (call layers args)
    (apply (cdar layers)
           (if (null? (cdr layers)) (%advised-original a) (lambda args (call (cdr layers) args)))
           args))
  (lambda args
    (if (null? (%advised-layers a)) (apply (%advised-original a) args) (call (%advised-layers a) args))))

;; For debuggers, it still looks like f, with a variable `advice'.
(define (%advised-procedure parts)
  (let ((a (and (> (vector-length parts) 1) (vector-ref parts 1))))
    (and (%advised? a) (cons (or (%description (%advised-original a)) (vector (%advised-name a) '() '() #f #f))
                            (list (cons 'advice (map (lambda (l) (if (symbol? (car l)) (car l) (cdr l))) (%advised-layers a))))))))

;; A symbol for a global variable with a procedure, or such a procedure: the symbol.
(define (%global-procedure-name x)
  (define (value-of name) (and (symbol? name) (symbol-bound? name) (symbol-value name)))
  (let ((name (cond ((symbol? x) x)
                    ((not (procedure? x)) #f)
                    (else (procedure-name x)))))
    (if (and (procedure? (value-of name)) (or (symbol? x) (eq? (value-of name) x)))
        name
        (error "not a global procedure that can be found by name:" x))))

;; Give x, a procedure or its name, another layer of advice. key says who wants it, so
;; that it can be removed or replaced alone.
(define (advise x g . key) (%add-advice! x g (if (pair? key) (car key) (list 'advice)) cons))
;; add: puts the layer in front of the others, or elsewhere.
(define (%add-advice! x g key add)
  (let* ((name (%global-procedure-name x)) (a (or (table-ref %advice-table name #f) (make-%advised name #f #f '()))))
    (set-%advised-layers! a (add (cons key g) (filter (lambda (l) (not (eq? (car l) key))) (%advised-layers a))))
    (when (not (%advised-wrapper a))
      (%add-disguise! %advised-procedure)
      (set-%advised-wrapper! a (%advice-wrapper a))
      (table-set! %advice-table name a))
    (%renew-advice! a)
    name))

;; Remove the advice with this key, or all that has no key.
(define (unadvise x . key)
  (let* ((name (%global-procedure-name x)) (a (table-ref %advice-table name #f)))
    (when a
      (set-%advised-layers! a
        (filter (lambda (l) (if (pair? key) (not (eq? (car l) (car key))) (symbol? (car l)))) (%advised-layers a)))
      (when (null? (%advised-layers a))
        (%renew-advice! a)
        (set-symbol-value! name (%advised-original a))
        (table-delete! %advice-table name)))
    name))

;; The procedure of this name, without its advice.
(define (%original name)
  (let ((a (table-ref %advice-table name #f))) (if a (%advised-original a) (symbol-value name))))

;; Somebody may have given the variable a new value: then that gets the advice.
(define (%renew-advice! a)
  (let ((name (%advised-name a)))
    (when (not (eq? (symbol-value name) (%advised-wrapper a)))
      (set-%advised-original! a (symbol-value name))
      (set-symbol-value! name (%advised-wrapper a)))))
(define (%renew-all-advice!) (for-each %renew-advice! (table-values %advice-table)))

(define (%advised-with key)              ; names
  (map %advised-name (filter (lambda (a) (assq key (%advised-layers a))) (table-values %advice-table))))

;;; ---------------------------------------------------------------- Tracing

;; Show each call of these procedures, and its result. Returns the names of all that are traced.
(define (trace . l)
  (for-each (lambda (x) (let ((name (%global-procedure-name x))) (advise name (%tracer name) 'trace))) l)
  (%advised-with 'trace))

(define (untrace . l)                   ; none: all
  (for-each (lambda (x) (unadvise x 'trace)) (if (null? l) (%advised-with 'trace) l))
  (%advised-with 'trace))

;; How deep we are inside of traced calls, a dynamic binding. New threads inherit it, so
;; it says whose it is.
(define-record %tracing thread depth)

(define (%tracer name)
  (lambda (next . args)
    (let* ((outer (%dynamic-ref 'tracing #f)) (t (%thread))
           (depth (if (and outer (or (eq? (%tracing-thread outer) t)
                                     (and (not (%tracing-thread outer)) (eq? t %main-thread))))
                      (%tracing-depth outer)
                      0)))
      (%trace-line depth (%brief (cons (or (procedure-name (%original name)) name) args) 200))
      (let ((value (%with-binding 'tracing (make-%tracing t (+ depth 1)) (lambda () (apply next args)))))
        (%trace-line depth (string-append "= " (%brief value 200)))
        value))))

(define (%trace-line depth text)
  (define (bars n) (if (= n 0) "" (string-append "| " (bars (- n 1)))))
  (let ((t (%thread)))
    (when (or (not t) (eq? t %main-thread)) (flush-output stdout))
    (write-string (string-append (%thread-label t)
                                 (if (> depth 15) (string-append (bars 15) "(" (number->string depth) ") ") (bars depth))
                                 text "\n")
                  stderr)))

;; Nothing for the main thread. One without a name gets a number for it.
(define-record %counter value)
(define %thread-numbers (make-%counter 0))
(define (%thread-label t)
  (define (next)
    (let ((n (%counter-value %thread-numbers)))
      (if (%record-word-cas! %thread-numbers 1 n (+ n 1)) (+ n 1) (next))))
  (cond ((or (not t) (eq? t %main-thread)) "")
        (else
         (if (not (thread-name t)) (set-thread-name! t (next)))
         (string-append "[" (%name->string (thread-name t)) "] "))))
