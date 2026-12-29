;;; smp.scm -- what Gerbil counts on when its threads run on several processors: a program for Tower's --gambit, run by smp.py. The
;;; argument names a test; it prints "ok" or what is wrong. Where a lock is Gerbil's, it is copied here in its shape.

(define (fail . what) (write what) (newline) (exit 1))
(define (run-threads n f)                 ; -> what (f i) returned in each
  (let ((ts (map (lambda (i) (make-thread (lambda () (f i)))) (iota n))))
    (for-each thread-start! ts)
    (map thread-join! ts)))
(define (times n f) (let loop ((k 0)) (if (< k n) (begin (f k) (loop (+ k 1))))))
(define several (not (equal? (configure-command-string) "")))

;; ---- A counter with ##vector-cas!
(define (cas)
  (let ((v (vector 0)) (threads 8) (rounds 100000))
    (define (add!)
      (let loop ((old (vector-ref v 0)))
        (let ((was (##vector-cas! v 0 (+ old 1) old)))
          (if (not (eq? was old)) (loop was)))))
    (run-threads threads (lambda (i) (times rounds (lambda (k) (add!) (vector-cas! v 0 (vector-ref v 0) 'never)))))
    (if (not (= (vector-ref v 0) (* threads rounds))) (fail 'lost (- (* threads rounds) (vector-ref v 0))))))

;; ---- The locks of std/sync/spinlock.ss and gerbil/runtime/util.ss: a vector #(taken owner), taken with ##vector-cas!. util.ss does not
;; ask `thread?' before it looks at the owner, which may not be there yet; that is Gerbil's, not tested here.
(define (make-lock) (vector 0 #f))
(define (lock! lk)
  (let again ((spin 0))
    (cond ((##fx= (##vector-cas! lk 0 1 0) 0) (##vector-set! lk 1 (current-thread)))
          ((##fx< spin 10) (if (not several) (##thread-yield!)) (again (##fx+ spin 1)))
          (else (let ((owner (##vector-ref lk 1)))
                  (if (and (thread? owner) (eq? owner (current-thread))) (##thread-deadlock-action!))
                  (##thread-yield!)
                  (again 0))))))
(define (unlock! lk) (##vector-set! lk 1 #f) (##vector-cas! lk 0 0 1))
(define (locks)
  (let ((lk (make-lock)) (v (vector 0 0)) (threads 8) (rounds 20000))
    (run-threads threads
                 (lambda (i) (times rounds (lambda (k)
                                             (lock! lk)
                                             (let ((a (vector-ref v 0)))
                                               (vector-set! v 0 (+ a 1))
                                               (if (= (remainder k 100) 0) (##thread-yield!))     ; held across a switch
                                               (vector-set! v 1 (+ (vector-ref v 1) 1)))
                                             (unlock! lk)))))
    (if (not (equal? v (vector (* threads rounds) (* threads rounds)))) (fail 'broken v))))

;; ---- A mailbox: two producers send numbered messages to one thread, which takes the second of two before the first, then drains with a
;; time limit. Each arrives once, in the order of its producer.
(define (mailbox)
  (let* ((n 5000)
         (seen (vector (make-vector n 0) (make-vector n 0)))
         (note! (lambda (m) (vector-set! (vector-ref seen (car m)) (cdr m) (+ 1 (vector-ref (vector-ref seen (car m)) (cdr m))))))
         (last (vector -1 -1))           ; of those taken from the front
         (front! (lambda (m)
                   (if (not (> (cdr m) (vector-ref last (car m)))) (fail 'order m (vector-ref last (car m))))
                   (vector-set! last (car m) (cdr m))
                   (note! m)))
         (receiver
          (make-thread
           (lambda ()
             (let loop ((k 0))
               (if (< k (quotient n 2))
                   (let* ((a (thread-mailbox-next 10 #f)) (b (thread-mailbox-next 10 #f)))
                     (if (not (and a b)) (fail 'late k))
                     (if (and (= (car a) (car b)) (not (< (cdr a) (cdr b)))) (fail 'order a b))
                     (thread-mailbox-extract-and-rewind)      ; takes b
                     (note! b)
                     (let ((c (thread-receive 10 #f)))
                       (if (not (eq? c a)) (fail 'not-first a c))
                       (front! c))
                     (loop (+ k 1)))))
             (let drain ()
               (let ((m (thread-receive 1 #f)))
                 (if m (begin (front! m) (drain)))))))))
    (thread-start! receiver)
    (run-threads 2 (lambda (p) (times n (lambda (i) (thread-send receiver (cons p i)) (if (= (remainder i 64) 0) (thread-yield!))))))
    (thread-join! receiver)
    (for-each (lambda (p) (times n (lambda (i) (if (not (= (vector-ref (vector-ref seen p) i) 1)) (fail 'times p i (vector-ref (vector-ref seen p) i))))))
              '(0 1))))

;; ---- The first dispatch of a method, as runtime/mop.ss specialize-class does it: who finds no table makes one, and publishes it without a
;; lock when it is complete. Many threads do that at once, for one class after the other: each sees all methods.
(define (dispatch)
  (let* ((classes 300) (methods 40)
         (all (let loop ((c 0) (l '())) (if (< c classes) (loop (+ c 1) (cons (vector #f) l)) (list->vector l)))))
    (define (table-of class)
      (or (vector-ref class 0)
          (let ((t (make-table test: eq?)))
            (times methods (lambda (m) (table-set! t m (* m m))))
            (vector-set! class 0 t)
            t)))
    (run-threads 8 (lambda (i)
                     (times classes (lambda (c)
                                      (let ((t (table-of (vector-ref all c))))
                                        (if (not (= (table-length t) methods)) (fail 'partial c (table-length t)))
                                        (times methods (lambda (m) (if (not (eqv? (table-ref t m #f) (* m m))) (fail 'missing c m))))
                                        (if (= (remainder c 16) 0) (thread-yield!)))))))))

;; ---- A table and a port that several threads write to, each under the program's own lock
(define (shared)
  (let ((m (make-mutex)) (t (make-table)) (out (open-output-string)) (threads 8) (rounds 2000))
    (run-threads threads
                 (lambda (i)
                   (times rounds (lambda (k)
                                   (mutex-lock! m)
                                   (table-set! t (cons i k) k)
                                   (table-set! t 'count (+ 1 (table-ref t 'count 0)))
                                   (write i out) (write-string " " out) (write k out) (newline out)
                                   (mutex-unlock! m)))))
    (if (not (= (table-ref t 'count) (* threads rounds) (- (table-length t) 1))) (fail 'count (table-ref t 'count) (table-length t)))
    (times threads (lambda (i) (times rounds (lambda (k) (if (not (eqv? (table-ref t (cons i k) #f) k)) (fail 'lost i k))))))
    (let ((in (open-input-string (get-output-string out))) (next (make-vector threads 0)))
      (let loop ((lines 0))
        (let ((i (read in)))
          (if (eof-object? i)
              (if (not (= lines (* threads rounds))) (fail 'lines lines))
              (let ((k (read in)))
                (if (not (eqv? k (vector-ref next i))) (fail 'line i k))
                (vector-set! next i (+ k 1))
                (loop (+ lines 1)))))))))

;; ---- What the stand-in itself changes for all threads, without a lock of the program: tables (each thread its own keys, so only their
;; insides are shared), serial numbers and gensym. On one processor the operations of tables are under (declare (not interrupts-enabled)),
;; in lib/srfi/69.sld; on several, under the stand-in's lock.
(define (stand-in)
      (let ((t (make-table)) (threads 8) (rounds 200))
        (run-threads threads
                     (lambda (i)
                       (times rounds (lambda (r)
                                       (times 1000 (lambda (k)
                                                     (let ((key (+ (* 1000 i) k)))
                                                       (table-set! t key k) (table-ref t key #f)
                                                       (if (odd? (+ r k)) (table-set! t key)))))))))
        (if (not (= (table-length t) (* threads 500))) (fail 'length (table-length t)))
        ;; In a table that need not grow, each key is put, taken out and put again: none is lost, none is there twice
        (let ((u (make-table size: 20000)))
          (run-threads threads
                       (lambda (i)
                         (times 60 (lambda (r)
                                     (times 500 (lambda (k)
                                                  (let ((key (+ (* 500 i) k)))
                                                    (table-set! u key k) (table-set! u key) (table-set! u key k))))))))
          (if (not (= (table-length u) (length (table->list u)) (* threads 500))) (fail 'again (table-length u))))
        (let ((names (run-threads threads (lambda (i) (let loop ((k 0) (l '())) (if (< k 2000) (loop (+ k 1) (cons (symbol->string (gensym)) l)) l)))))
              (seen (make-table)))
          (for-each (lambda (l) (for-each (lambda (s) (if (table-ref seen s #f) (fail 'twice s)) (table-set! seen s #t)) l)) names))
        (let ((numbers (run-threads threads (lambda (i) (let loop ((k 0) (l '())) (if (< k 2000) (loop (+ k 1) (cons (object->serial-number (list i k)) l)) l)))))
              (seen (make-table)))
          (for-each (lambda (l) (for-each (lambda (n) (if (table-ref seen n #f) (fail 'number-twice n)) (table-set! seen n #t)
                                                     (if (not (pair? (serial-number->object n #f))) (fail 'no-object n))) l)) numbers))))

;; ---- A thread under (declare (not interrupts-enabled)) is left to no other on its processor, but the processors still collect garbage
;; together: while one waits there, another allocates more than the heap holds, many times. On one processor nothing else could run: not asked.
(define (spin-quietly started flag)        ; without allocating
  (declare (not interrupts-enabled))
  (vector-set! started 0 #t)
  (let loop () (if (not (##vector-cas! flag 0 #f #f)) (loop))))
(define (allocate-quietly started flag)
  (declare (not interrupts-enabled))
  (vector-set! started 0 #t)
  (let loop ((l '()) (n 0)) (if (not (##vector-cas! flag 0 #f #f)) (if (< n 100) (loop (cons n l) (+ n 1)) (loop '() 0)))))
(define (quiet)
  (if several
      (for-each (lambda (wait)
                  (let* ((started (vector #f)) (flag (vector #f))
                         (waiting (make-thread (lambda () (wait started flag)))))
                    (thread-start! waiting)
                    (let loop () (if (not (##vector-cas! started 0 #f #f)) (begin (thread-yield!) (loop))))
                    (run-threads 1 (lambda (i) (times 3000 (lambda (k) (make-vector 10000 k)))))
                    (##vector-cas! flag 0 #t #f)
                    (thread-join! waiting)))
                (list spin-quietly allocate-quietly))))

(let ((test (cadr (command-line))))
  (cond ((assoc test (list (cons "cas" cas) (cons "locks" locks) (cons "mailbox" mailbox) (cons "dispatch" dispatch) (cons "shared" shared) (cons "stand-in" stand-in) (cons "quiet" quiet)))
         => (lambda (p) ((cdr p)) (display "ok") (newline)))
        (else (fail 'no-such-test test))))
