;; SRFI 21: priorities. run.sh runs this on 1, 3 and all cores. More threads than processors compute until something has happened that a thread with a
;; higher priority has to do: if that one did not get a processor, or did not lend its priority, this program would never end.
(import (scheme base) (scheme write) (scheme process-context) (srfi 21) (check)
        (prefix (only (tower core) new-mutex mutex-state mutex-lock! mutex-unlock!) t:))

(define (iota n) (do ((i (- n 1) (- i 1)) (l '() (cons i l))) ((< i 0) l)))
(define me (current-thread))
(define (in-order f l) (if (null? l) '() (let ((x (f (car l)))) (cons x (in-order f (cdr l))))))       ; `map' may do it in any
(define (thread p thunk) (let ((t (make-thread thunk))) (thread-base-priority-set! t p) t))
(define (start p thunk) (thread-start! (thread p thunk)))
;; For another thread to do something. With thread-yield! only those with at least our priority would run.
(define-syntax wait-until (syntax-rules () ((_ e) (let loop () (if (not e) (begin (thread-sleep! .001) (loop)))))))

(check (list (thread-base-priority me) (thread-priority-boost me) (thread-quantum me)) => '(0. 1e-6 .005))
(check (let ((t (thread 2 list)))
         (thread-priority-boost-set! t 1/4) (thread-quantum-set! t 1/50)
         (list (thread-base-priority t) (thread-priority-boost t) (thread-quantum t)))
       => '(2. .25 .02))
(check-error (thread-base-priority-set! me 'high))
(check-error (thread-quantum-set! me -1))
;; a new thread has what its parent has
(check (thread-join! (start 3 (lambda () (thread-base-priority (make-thread list))))) => 3.)

;; `busy' computes on all processors, with priority 0, while (thunk) runs with priority 10.
(define (above-the-busy thunk)
  (let ((done? #f))
    (thread-base-priority-set! me 10)
    (let ((busy (map (lambda (i) (start 0 (lambda () (let loop () (if (not done?) (loop)))))) (iota 100))))
      (let ((x (thunk)))
        (set! done? #t)
        (for-each thread-join! busy)
        (thread-base-priority-set! me 0)
        x))))
(check (above-the-busy (lambda () (thread-sleep! .001) 'woken)) => 'woken)
(check (above-the-busy (lambda () (apply + (map thread-join! (map (lambda (i) (start 5 (lambda () i))) (iota 20)))))) => 190)
(check (above-the-busy (lambda ()        ; many times to and fro
         (let* ((m (make-mutex)) (c (make-condition-variable)) (turn 0) (n 2000)
                (play (lambda (who) (let loop ((i 0))
                                      (mutex-lock! m)
                                      (cond ((= i n) (mutex-unlock! m) n)
                                            ((= turn who) (set! turn (- 1 who)) (condition-variable-broadcast! c) (mutex-unlock! m) (loop (+ i 1)))
                                            (else (mutex-unlock! m c) (loop i))))))
                (t (start 5 (lambda () (play 1)))))
           (list (play 0) (thread-join! t)))))
       => '(2000 2000))

;; A thread of low priority has the mutex: it must get the priority of the one that waits.
(define (inversion locks)               ; through so many mutexes, each held by one who waits for the next
  (above-the-busy
   (lambda ()
     (let* ((l (map (lambda (i) (make-mutex)) (iota locks))) (ready 0) (go? #f)
            (holder (lambda (own next)
                      (lambda ()
                        (mutex-lock! own)
                        (set! ready (+ ready 1))
                        (if next (begin (mutex-lock! next) (mutex-unlock! next)) (wait-until go?))
                        (mutex-unlock! own)
                        (thread-base-priority (current-thread))))))
       ;; They take their mutexes while they have a high priority. Then they get a low one.
       (let loop ((l l) (next #f) (n 1) (threads '()))
         (cond ((null? l)
                (for-each (lambda (t) (thread-base-priority-set! t -5)) threads)
                (set! go? #t)
                (mutex-lock! next)
                (mutex-unlock! next)
                'got-it)
               (else
                (let ((t (start 11 (holder (car l) next))))
                  (wait-until (= ready n))
                  (loop (cdr l) (car l) (+ n 1) (cons t threads))))))))))
(check (inversion 1) => 'got-it)
(check (inversion 2) => 'got-it)
(check (inversion 5) => 'got-it)

;; Of those that wait, the highest goes first; and among equals, the one that came first. We look at the queue of the mutex to know that each
;; waits before the next one comes.
(define (waiting m)                     ; how many: see lib/threads.scm
  (let ((s (t:mutex-state m))) (if (pair? s) (+ (length (cadr s)) (length (cddr s))) 0)))
(define (order-of-waking)
  (let ((m (t:new-mutex)) (log '()))
    (t:mutex-lock! m)
    (let ((l (in-order (lambda (p)
                    (let* ((n (waiting m)) (t (start (car p) (lambda () (t:mutex-lock! m) (set! log (cons (cdr p) log)) (t:mutex-unlock! m)))))
                      (wait-until (> (waiting m) n))
                      t))
                  '((1 . a) (3 . b) (2 . c) (3 . d) (1 . e)))))
      (t:mutex-unlock! m)
      (for-each thread-join! l)
      (reverse log))))
(check (begin (thread-base-priority-set! me 4) (let ((x (order-of-waking))) (thread-base-priority-set! me 0) x))
       => '(b d c a e))

;; Equal ones share the time.
(check (let* ((stop? #f) (l (map (lambda (i) (start 0 (lambda () (let loop ((n 0)) (if stop? n (loop (+ n 1))))))) (iota 100))))
         (thread-base-priority-set! me 1)
         (thread-sleep! 1.5)
         (set! stop? #t)
         (let ((counts (map thread-join! l))) (thread-base-priority-set! me 0) (> (apply min counts) 0)))
       => #t)
(finish)
