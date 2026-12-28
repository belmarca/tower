;; Does exploring only some schedules find everything that can happen? Random programs
;; of a few steps are run under all schedules, one by one, then as check-schedules does it. The
;; results that are possible must be the same. Arguments: number of programs, the first.

(define count (if (pair? (command-line)) (string->number (car (command-line))) 300))
(define first (if (and (pair? (command-line)) (pair? (cdr (command-line)))) (string->number (cadr (command-line))) 0))

(define seed 0)
(define (random n)
  (set! seed (remainder (* seed 48271) 2147483647))
  (remainder (quotient seed 1024) n))
(define (choose . l) (list-ref l (random (length l))))

(define-record shared a b lock)
(define (random-step)
  (case (random 8)
    ((0 1) (list 'read (random 2)))
    ((2 3) (list 'write (random 2) (random 3)))
    ((4) (list 'swap (random 2) (random 3) (random 3)))
    ((5) (list 'copy (random 2)))
    ((6) '(signal))
    (else (list 'locked (random 2)))))
(define (random-program)                ; at most one of the long steps, or there are too many schedules
  (let* ((threads (choose 2 2 3)) (n (if (= threads 2) 4 2)))
    (let loop ()
      (let* ((l (map (lambda (i) (map (lambda (j) (random-step)) (iota (+ 1 (random n))))) (iota threads)))
             (long (filter (lambda (s) (memq (car s) '(locked signal))) (append-map (lambda (l) l) l))))
        (if (> (length long) (if (= threads 2) 1 0)) (loop) l)))))

(define (get s i) (if (= i 0) (shared-a s) (shared-b s)))
(define (put! s i v) (if (= i 0) (set-shared-a! s v) (set-shared-b! s v)))
(define (run-step step s)               ; returns what the thread has seen
  (match step
    (('read i) (get s i))
    (('write i v) (put! s i v) '-)
    (('swap i old new) (%record-cas! s (+ i 1) old new))
    (('copy i) (let ((v (get s i))) (put! s (- 1 i) v) v))
    (('locked i) (mutex-lock! (shared-lock s)) (let ((v (get s i))) (put! s i (+ v 1)) (mutex-unlock! (shared-lock s)) v))
    (('signal) (thread-yield) '-)))

;; Without spawn, which has too many steps: the threads get their processors here. The first thread ends at once, so the outcome is always `deadlock'.
(define (outcomes program bound reduce? limit)     ; all results, sorted; #f if there are too many schedules
  (define results (make-table))
  (define runs 0)
  (define s #f)
  (define seen #f)
  (define (thunk)
    (set! s (make-shared 0 0 (new-mutex)))
    (set! seen (map (lambda (steps) (list '())) program))
    (for-each (lambda (steps seen)
                (let ((t (make-thread #f #f '() #f #f #f #f #f #f)))
                  (%new-context! %running %op:start
                                 (lambda ()
                                   (%set-thread! t)
                                   (for-each (lambda (step) (let ((v (run-step step s))) (set-car! seen (cons v (car seen))))) steps)
                                   (%schedule))
                                 t #f)))
              program seen)
    (%schedule))
  (set! %bound bound)
  (set! %reduce? reduce?)
  (set! %node-count 0)
  (let loop ()
    (let ((outcome (%run thunk 0)))
      (set! runs (+ runs 1))
      (if (not (eq? outcome 'redundant))
          (table-set! results (with-output-to-string (lambda () (write (list outcome (shared-a s) (shared-b s) (mutex-state (shared-lock s)) seen)))) #t))
      (cond ((not (%next-schedule!)) (set! %reduce? #t) (list (sort (table-keys results) string<?) runs))
            ((> runs limit) (set! %reduce? #t) #f)
            (else (loop))))))

(define all-runs 0)
(define reduced-runs 0)
(define compared 0)
(define failures 0)
(let loop ((i first))
  (if (< i (+ first count))
      (begin
        (set! seed (+ (* i 7919) 17))
        (random 2)
        (let* ((program (random-program)) (naive (outcomes program #f #f 20000)))
          (if naive
              (let ((reduced (outcomes program #f #t 20000)) (bounded (outcomes program 100 #t 20000)))
                (set! compared (+ compared 1))
                (set! all-runs (+ all-runs (cadr naive)))
                (set! reduced-runs (+ reduced-runs (cadr reduced)))
                (if (not (and (equal? (car naive) (car reduced)) (equal? (car naive) (car bounded))))
                    (begin (set! failures (+ failures 1))
                           (print "FAILED " i ": " program)
                           (print (length (car naive)) " results, with reduction " (length (car reduced)) ", with a bound " (length (car bounded))))))))
        (loop (+ i 1)))))
(print "reduction: " compared " programs compared, " (- count compared) " had too many schedules; runs: "
       all-runs " for all, " reduced-runs " with reduction; " failures " failures")
(exit (if (= failures 0) 0 1))
