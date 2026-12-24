;;; threads.scm -- (tower threads): the threads of the core for R7RS programs.
;;;
;;; Channels, mutexes and conditions are those of lib/threads.scm, as they are.
;;; What differs is what surrounds the body of a thread: exceptions, dynamic-wind
;;; and numbers are those of R7RS.

;; A thread inherits parameters, among them the current ports. It is not inside of
;; the calls to dynamic-wind that its parent is in: to leave those is up to the
;; parent. An exception that nobody handles leaves its own, and ends it.
(define (r7:spawn thunk . name)
  (%with-binding 'winds '()
    (lambda ()
      (let ((outside (%dynamic)))
        (%spawn thunk name
          (lambda (t x)
            (%rewind! (%winds) '())
            (%set-dynamic! outside)
            (%report-failure t x)))))))

(define (%report-failure t x)
  (let ((name (thread-name t)))
    (r7:write-string (utf8->text (string-append "error in thread" (if name (string-append " " (%name->string name)) "")
                                                ": " (%exception->string x) "\n"))
                     (r7:current-error-port))))

(define (r7:thread-join t)
  (%wait-for-end t)
  (if (thread-ok? t) (thread-result t) (r7:raise (thread-result t))))
(define (r7:touch t) (r7:thread-join t))

;; f is applied like by `map', each time in a thread of its own.
(define (r7:parallel-map f . lists)
  (map r7:thread-join
       (apply map (lambda args (r7:spawn (lambda () (apply f args)))) lists)))

(define (r7:sleep seconds) (sleep (r7:inexact seconds)))

;; Unlocks also when the thunk is left by an exception or a continuation.
(define (%call-with-mutex m thunk)
  (r7:dynamic-wind (lambda () (mutex-lock! m)) thunk (lambda () (mutex-unlock! m))))

;; The mutex is not ours while we wait. Whoever makes us leave from here, by an exception
;; or a continuation, will find it locked, as `with-mutex' expects.
(define (r7:wait-in! room m)
  (%with-binding 'winds (cons (vector (lambda () (mutex-unlock! m)) (lambda () (mutex-lock! m)) (%dynamic)) (%winds))
    (lambda () (wait-in! room m))))
