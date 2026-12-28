;;; priorities.scm -- some threads before others.
;;;
;;; As in SRFI 21 (Marc Feeley, 2001) and Gambit's lib/_thread.scm: of the threads that are ready, those with the highest priority run, on all
;;; processors; and a thread that holds a mutex has at least the priority of those that wait for it, else one of
;;; middle priority could keep all of them waiting (`priority inheritance': Sha, Rajkumar, Lehoczky, 1990).
;;;
;;; Here is what depends on who waits for whom; the queue is in runtime/c/scheduler.c. The numbers are in the record `self' of a thread:
;;; its base, what the program has said; and its rank, what counts. A thread without that record has priority 0. All this
;;; costs nothing until the first call of `%set-priority!': then %ranking has the procedures below, and those that wait for a mutex, or leave it to others,
;;; call the procedures below.

(define (%self-ref t field) (let ((self (thread-more t))) (or (and self (field self)) 0.)))
(define (%rank-of t) (%self-ref (if (choice? t) (choice-thread t) t) self-rank))         ; a choice: in the queue of a channel, by `select'

;; The rank of t may have changed: say so. If it has, that is of importance for the owner of the mutex that t waits for, and so on.
(define (%rerank! t)
  (%self t)
  (if (%rank! t)
      (let* ((x (thread-waits-for t)) (x (if (timed? x) (timed-what x) x)))
        (if (mutex? x) (%lend! x)))))

;; Somebody waits for m: its owner has at least their rank. It keeps a list of such mutexes.
(define (%lend! m)
  (let ((owner (mutex-owner m)))
    (if (thread? owner)
        (let* ((self (%self owner)) (lent (self-lent self)))
          (cond ((memq m lent) (%rerank! owner))
                ((%record-word-cas! self %self:lent lent
                   (cons m (filter (lambda (m) (eq? owner (mutex-owner m))) lent)))
                 (%rerank! owner))      ; %rank! looks whether it still is the owner. The next one is told by `%hand-over!'
                (else (%lend! m)))))))

;; The queue q of threads, not empty, with that of the highest rank first; of several, the one that came first.
(define (%highest-first q)
  (let* ((l (append (car q) (reverse (cdr q))))
         (best (fold-left (lambda (best t) (if (> (%rank-of t) (%rank-of best)) t best)) (car l) (cdr l))))
    (cons (cons best (filter (lambda (t) (not (eq? t best))) l)) '())))

;; What a program can set: numbers.
(define (%set-priority! t x)
  (set! %ranking (vector %highest-first %lend! %rerank! %inherit!))
  (set-self-base! (%self t) x)
  (%rerank! t))
;; A new thread begins with what its parent has.
(define (%inherit! t parent)
  (let ((from (thread-more parent)))
    (if from
        (begin
          (set-self-boost! (%self t) (self-boost from))
          (set-self-quantum! (%self t) (self-quantum from))
          (%set-priority! t (or (self-base from) 0.))))))
