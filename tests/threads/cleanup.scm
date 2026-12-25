;; Thousands of errors, sent to threads that lock, stand in line, wait for notifications, sleep and
;; end. At the end all mutexes are free, and each clean-up has been done once.
(define rounds (if (pair? (command-line)) (string->number (car (command-line))) 20))
(set! %report-thread-error (lambda (t c) #f))
(define (times n f) (let loop ((i 0)) (if (< i n) (begin (f i) (loop (+ i 1))))))

(define-record count n)                 ; changed by several threads
(define (count! c) (let ((n (count-n c))) (if (not (%record-cas! c 1 n (+ n 1))) (count! c))))
(define bodies (make-count 0))
(define begun (make-count 0))
(define done (make-count 0))
(define mistakes (make-count 0))
(define sent (make-count 0))

(define (mine! m) (if (not (%mine? m)) (count! mistakes)))
(define (locked m thunk) (with-mutex m (mine! m) (let ((value (thunk))) (mine! m) value)))
(define (work a b room i)
  (case (remainder i 6)
    ((0) (locked a (lambda () #f)))
    ((1) (locked a (lambda () (thread-yield) (locked b (lambda () (thread-yield))))))        ; always a before b
    ((2) (locked a (lambda ()
                     (try (lambda () (wait-in! room a))
                          (lambda (c) (mine! a) (raise c))))))
    ((3) (locked b (lambda () (sleep 0.00001))))
    ((4) (with-cleanup (lambda () (count! bodies) (thread-yield))
                       ;; It waits, so that much can come meanwhile; and it is inside of another one.
                       (lambda () (count! begun) (locked b (lambda () (thread-yield))) (count! done))))
    (else (locked a (lambda () (notify-all! room))) (locked b (lambda () (notify-one! room))))))

(define (one-round r)
  (let* ((a (new-mutex)) (b (new-mutex)) (room (new-waiting-room))
         (workers (map (lambda (k) (spawn (lambda ()
                                            (let loop ((i k))
                                              ;; Many errors are handled here, and work goes on.
                                              (try (lambda () (times 6 (lambda (j) (work a b room (+ i j)))))
                                                   (lambda (c) (if (eq? c 'end) (raise c))))
                                              (loop (+ i 1))))))
                       (iota 12)))
         (hitters (map (lambda (k) (spawn (lambda ()
                                            (times 5 (lambda (i)
                                                       (for-each (lambda (t) (if (thread-raise! t (if (= i 4) 'end 'enough)) (count! sent))
                                                                             (if (= 0 (remainder (+ i k) 3)) (thread-yield)))
                                                                 workers))))))
                       (iota 4))))
    (for-each thread-join hitters)
    ;; An `end' may have been replaced by an `enough' that came later.
    (for-each (lambda (t)
                (let again () (if (thread-raise! t 'end) (begin (count! sent) (thread-yield) (again))))
                (try (lambda () (thread-join t)) (lambda (c) c)))
              workers)
    (if (or (mutex-owner a) (mutex-owner b)) (count! mistakes))))

(times rounds one-round)
(define ok? (and (= (count-n mistakes) 0) (> (count-n bodies) 0) (<= (count-n bodies) (count-n begun)) (= (count-n begun) (count-n done))))
(print (if ok? "ok" "FAILED") ": errors sent: " (count-n sent) ", mistakes: " (count-n mistakes) ", bodies: " (count-n bodies)
       ", clean-ups begun: " (count-n begun) ", done: " (count-n done))
(exit (if ok? 0 1))
