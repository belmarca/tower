;;; ports.scm -- threads that share an output port, and are interrupted while they write.

(include "../lib/check.scm")

(define (times n f) (let loop ((i 0)) (if (< i n) (begin (f i) (loop (+ i 1))))))
(define (for-all? ok? l) (every ok? l))

;; String ports once had no mutex: text got lost, and byte-set! failed inside of print.
(define (lines threads n)
  (filter (lambda (l) (< 0 (string-length l)))
          (string-split (with-output-to-string
                         (lambda () (parallel-map (lambda (i) (times n (lambda (j) (print "<" i " " 'symbol " \x3bb;" j ">"))))
                                                  (iota threads))))
                        #\newline)))
(define (whole? l)
  (let ((n (string-length l)))
    (and (= 60 (byte-ref l 0)) (= 62 (byte-ref l (- n 1))) (= 1 (length (filter (lambda (c) (eq? c #\<)) (string->list l)))))))
(for-each (lambda (threads)
            (let ((l (lines threads 300)))
              (check (length l) (* threads 300))
              (check (for-all? whole? l) #t)))
          '(1 2 8 40))

;; An interrupted thread first finishes what it is writing. If it left, or printed
;; something else, in the middle of it, the port would stay locked for ever.
(define port (open-output-file "/dev/null"))
(define (print-forever) (write-string "some text" port) (display '(1 2 3) port) (print-forever))
;; A thread that prints until something is raised in it, and returns that.
(define (new-printer)
  (let* ((ready (vector #f))
         (t (spawn (lambda () (try (lambda () (vector-set! ready 0 #t) (print-forever)) (lambda (c) c))))))
    (let wait () (if (not (vector-ref ready 0)) (begin (thread-yield) (wait))))
    t))
(define (interrupted-while-printing i f)
  (let ((t (new-printer)))              ; on one core, it is stopped by the clock, anywhere
    (times (* 100 i) (lambda (i) i))
    (thread-interrupt! t f)
    (write-string "from outside" port)
    t))
(times 100 (lambda (i)
             (let ((t (interrupted-while-printing i (lambda () (raise 'enough)))))
               (if (not (eq? (thread-join t) 'enough)) (check i 'enough)))))
(times 100 (lambda (i)
             (let ((t (interrupted-while-printing i (lambda () (write-string "on top" port)))))
               (thread-interrupt! t (lambda () (raise 1)))
               (if (not (eq? (thread-join t) 1)) (check i 1)))))
;; No request is lost; and a thread can interrupt itself.
(define called (make-vector 21 #f))
(define (note i) (lambda () (vector-set! called i #t)))
(define (wait-for-calls i) (if (< i 20) (if (vector-ref called i) (wait-for-calls (+ i 1)) (begin (thread-yield) (wait-for-calls i)))))
(let ((t (new-printer)))
  (for-each (lambda (i) (thread-interrupt! t (note i))) (iota 20))
  (wait-for-calls 0)
  (thread-interrupt! t (lambda () (raise 'end)))
  (check (thread-join t) 'end))
(thread-interrupt! (current-thread) (note 20))
(check (vector-ref called 20) #t)

;; Whoever cannot write leaves the port to others.
(define full (open-output-file "/dev/full"))
(define (fill) (try (lambda () (write-string "x" full) (flush-output full) 'written) (lambda (c) 'error)))
(check (if (memq 'error (parallel-map (lambda (i) (fill)) (iota 20))) #t #f) #t)

;; An operation that fails leaves the port to others, and the thread can go on, and be interrupted.
(define (kind thunk) (try (lambda () (thunk) 'nothing) condition-kind))
(define (bad-arguments)
  (list (kind (lambda () (write-string 5 port))) (kind (lambda () (write-char "a" port))) (kind (lambda () (write-byte 256 port)))
        (kind (lambda () (write-byte #\a port))) (kind (lambda () (display 1 'port))) (kind (lambda () (write-limited 1 port 'deep 5))) (thread-pending (current-thread))
        (mutex-owner (output-port-mutex port))))
(check (thread-join (spawn bad-arguments)) '(write-string write-char write-byte write-byte output-port-mutex write-limited #f #f))
(check (bad-arguments) '(write-string write-char write-byte write-byte output-port-mutex write-limited #f #f))

;; A thread that is ending can print, and stays closed to interruptions.
(check (thread-join (spawn (lambda ()
                             (let ((me (current-thread)))
                               (set-thread-pending! me 'closed)
                               (write-string "last words" port)
                               (let ((pending (thread-pending me)))
                                 (set-thread-pending! me #f)
                                 (list pending (mutex-owner (output-port-mutex port))))))))
       '(closed #f))

(finish)
