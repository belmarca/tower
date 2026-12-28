;;; SRFI 21: real-time multithreading. Marc Feeley, 2001. This is SRFI 18 with priorities: see lib/priorities.scm, and docs/THREADS.md for what is
;;; promised. A program that only imports this one, and never sets anything, has the same scheduler as all others.
(define-library (srfi 21)
  (export current-thread thread? make-thread thread-name thread-specific thread-specific-set!
          thread-base-priority thread-base-priority-set! thread-priority-boost thread-priority-boost-set! thread-quantum thread-quantum-set!
          thread-start! thread-yield! thread-sleep! thread-terminate! thread-join!
          mutex? make-mutex mutex-name mutex-specific mutex-specific-set! mutex-state mutex-lock! mutex-unlock!
          condition-variable? make-condition-variable condition-variable-name condition-variable-specific
          condition-variable-specific-set! condition-variable-signal! condition-variable-broadcast!
          current-time time? time->seconds seconds->time
          current-exception-handler with-exception-handler raise
          join-timeout-exception? abandoned-mutex-exception? terminated-thread-exception? uncaught-exception?
          uncaught-exception-reason)
  (import (scheme base) (scheme inexact) (srfi 18)
          (prefix (only (tower core) %self self-base self-boost self-quantum set-self-boost! set-self-quantum! %set-priority!) t:))
  (begin
    (define (priority x) (if (and (real? x) (not (nan? x))) (inexact x) (error "not a priority" x)))
    (define (get field otherwise) (lambda (t) (or (field (t:%self t)) otherwise)))

    (define thread-base-priority (get t:self-base 0.))
    (define (thread-base-priority-set! t x) (t:%set-priority! t (priority x)) (if #f #f))

    ;; Added when a thread is woken, until it has used up its quantum. The document wants it to be small: so it only decides
    ;; between threads whose priority is the same.
    (define thread-priority-boost (get t:self-boost 1e-6))       ; as in Gambit; BOOST in runtime/c/scheduler.c
    (define (thread-priority-boost-set! t x)
      (t:set-self-boost! (t:%self t) (priority x))
      (t:%set-priority! t (thread-base-priority t))
      (if #f #f))

    ;; In seconds; we count milliseconds, and at least one.
    (define (thread-quantum t) (let ((q (t:self-quantum (t:%self t)))) (if q (/ q 1000.) .005)))
    (define (thread-quantum-set! t x)
      (if (not (and (real? x) (>= x 0))) (error "not a quantum" x))
      (t:set-self-quantum! (t:%self t) (max 1 (exact (round (* 1000 (min x 1000000))))))
      (t:%set-priority! t (thread-base-priority t))
      (if #f #f))))
