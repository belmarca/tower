;;; threads.scm -- (tower threads): the threads of the core for R7RS programs.
;;;
;;; Channels, mutexes and conditions are those of lib/threads.scm, as they are.
;;; What differs is what surrounds the body of a thread: exceptions, dynamic-wind
;;; and numbers are those of R7RS.

;; What a thread that ended with an exception gives to `thread-join'.
(define-record failure object)

;; A thread inherits parameters, among them the current ports. It is not inside of
;; the calls to dynamic-wind that its parent is in: to leave those is up to the
;; parent. An exception ends the thread after leaving its own.
(define (r7:spawn thunk . name)
  (define (run)
    ((r7:call/cc
      (lambda (leave)
        (let ((result (with-handler (lambda (x) (leave (lambda () (%fail x)))) thunk)))
          (lambda () result))))))
  (%with-binding 'winds '() (lambda () (apply spawn run name))))

(define (%fail x)
  (let ((name (thread-name (current-thread))))
    (r7:write-string (utf8->text (string-append "error in thread" (if name (string-append " " (%name->string name)) "")
                                                ": " (%exception->string x) "\n"))
                     (r7:current-error-port))
    (make-failure x)))

(define (r7:thread-join t)
  (let ((result (thread-join t)))
    (if (failure? result) (r7:raise (failure-object result)) result)))
(define (r7:touch t) (r7:thread-join t))

;; f is applied like by `map', each time in a thread of its own.
(define (r7:parallel-map f . lists)
  (map r7:thread-join
       (apply map (lambda args (r7:spawn (lambda () (apply f args)))) lists)))

(define (r7:sleep seconds) (sleep (r7:inexact seconds)))

;; Unlocks also when the thunk is left by an exception or a continuation.
(define (%call-with-mutex m thunk)
  (r7:dynamic-wind (lambda () (mutex-lock! m)) thunk (lambda () (mutex-unlock! m))))
