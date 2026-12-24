;; Channels and select against a specification. Random programs of two or three threads, which
;; send, receive, select and close, are run under all schedules, or as many as allowed; what
;; each thread has received, and who waits at the end, must be one of the outcomes of a
;; simple model of channels, where each operation happens at once.
;;
;; Arguments: number of programs, the first, runs for each.

(define arguments (map string->number (command-line)))
(define (argument n default) (if (> (length arguments) n) (list-ref arguments n) default))
(define count (argument 0 60))
(define first (argument 1 0))
(define limit (argument 2 2000))

(define seed 0)
(define (random n) (set! seed (remainder (* seed 48271) 2147483647)) (remainder (quotient seed 1024) n))

;; An operation: (send c v), (receive c), (close c), (select operation ...), (select-or-late operation ...)
(define next-value 0)
(define (random-exchange)
  (if (= (random 2) 0) (list 'receive (random 2))
      (begin (set! next-value (+ next-value 1)) (list 'send (random 2) next-value))))
(define (random-operation)
  (case (random 9)
    ((0 1 2 3) (random-exchange))
    ((4 5 6) (list 'select (random-exchange) (random-exchange)))
    ((7) (list 'select-or-late (random-exchange) (random-exchange)))
    (else (list 'close (random 2)))))
(define (random-program)                ; ((capacity of 0, of 1) thread ...)
  (set! next-value 0)
  (let ((n (+ 2 (random 2))))
    (cons (list (random 2) (random 2))
          (map (lambda (i) (map (lambda (j) (random-operation)) (iota (+ 1 (random (- 4 n)))))) (iota n)))))

;; ---- The model. State: ((values, oldest first) ... for each channel) (open? ...) (rest of thread ...) (results of thread ...)

(define (replace l i x) (if (= i 0) (cons x (cdr l)) (cons (car l) (replace (cdr l) (- i 1) x))))

(define (outcomes program)              ; all results at the end, as strings
  (define capacities (car program))
  (define seen (make-table))
  (define results (make-table))
  (define (advance threads done i result) ; thread i has done its operation
    (list (replace threads i (cdr (list-ref threads i))) (replace done i (cons result (list-ref done i)))))
  ;; What thread i offers now: (which operation . result if done, given a value)
  (define (exchanges threads i)
    (let ((l (list-ref threads i)))
      (if (null? l) '()
          (match (car l)
            (('send c v) (list (list 'send c v (lambda (x) 'sent))))
            (('receive c) (list (list 'receive c #f (lambda (x) x))))
            (('close c) '())
            ((_ . l) (map (lambda (o n) (list (car o) (cadr o) (if (eq? (car o) 'send) (caddr o) #f)
                                              (lambda (x) (list n (if (eq? (car o) 'send) 'sent x)))))
                          l (iota (length l))))))))
  (define (step values open threads done)
    (let ((key (with-output-to-string (lambda () (write (list values open threads done))))))
      (if (not (table-has? seen key))
          (let ((stuck? #t))
            (define (go values open next) (set! stuck? #f) (step values open (car next) (cadr next)))
            (table-set! seen key #t)
            (for-each
             (lambda (i)
               (match (list-ref threads i)
                 ((('close c) . _) (go values (replace open c #f) (advance threads done i 'closed)))
                 ((('select-or-late . _) . _) (go values open (advance threads done i 'late)))
                 (_ #f))
               (for-each
                (lambda (e)
                  (let* ((c (cadr e)) (l (list-ref values c)) (finish (cadddr e)))
                    (if (eq? (car e) 'send)
                        (begin
                          (if (not (list-ref open c))
                              ;; Too late: an error. Or it has been waiting already, and may do so for ever.
                              (let ((was-stuck stuck?)) (go values open (advance threads done i 'error)) (set! stuck? was-stuck)))
                          (if (< (length l) (list-ref capacities c))
                              (go (replace values c (append l (list (caddr e)))) open (advance threads done i (finish #f))))
                          ;; Meet a receiver. Values in the channel go first.
                          (if (null? l)
                              (for-each
                               (lambda (j)
                                 (if (not (= i j))
                                     (for-each
                                      (lambda (r)
                                        (if (and (eq? (car r) 'receive) (= (cadr r) c))
                                            (let ((next (advance threads done i (finish #f))))
                                              (go values open (advance (car next) (cadr next) j ((cadddr r) (caddr e)))))))
                                      (exchanges threads j))))
                               (iota (length threads)))))
                        (cond ((pair? l) (go (replace values c (cdr l)) open (advance threads done i (finish (car l)))))
                              ((not (list-ref open c)) (go values open (advance threads done i (finish 'end))))))))
                (exchanges threads i)))
             (iota (length threads)))
            (if stuck? (table-set! results (show done) #t))))))
  (step '(() ()) '(#t #t) (cdr program) (map (lambda (t) '()) (cdr program)))
  results)
(define (show done) (with-output-to-string (lambda () (write done))))

;; ---- The real thing

(define (run-operation o channels)
  (define (channel c) (list-ref channels c))
  (define (received x) (if (eof-object? x) 'end x))
  (define (select-2 a b late?)
    ;; `select' is a macro: this is what it expands to.
    (let ((r (%select (vector (cons (channel (cadr a)) (if (eq? (car a) 'send) (cddr a) #f))
                              (cons (channel (cadr b)) (if (eq? (car b) 'send) (cddr b) #f)))
                      (if late? 1 #f) #f)))
      (if (eq? (car r) 'timeout) 'late
          (list (car r) (if (eq? (car (if (= (car r) 0) a b)) 'send) 'sent (received (cdr r)))))))
  (try (lambda ()
         (match o
           (('send c v) (channel-send! (channel c) v) 'sent)
           (('receive c) (received (channel-receive! (channel c))))
           (('close c) (channel-close! (channel c)) 'closed)
           (('select a b) (select-2 a b #f))
           (('select-or-late a b) (select-2 a b #t))))
       (lambda (c) 'error)))

(define failures 0)
(define complete 0)
(define possible 0)
(define reached 0)
(let loop ((i first))
  (if (< i (+ first count))
      (begin
        (set! seed (+ (* i 7919) 17))
        (random 2)
        (let* ((program (random-program)) (allowed (outcomes program)) (found (make-table)) (runs 0))
          (define (thunk)
            (let* ((channels (map new-channel (car program))) (done (map (lambda (t) (list '())) (cdr program))))
              (for-each (lambda (operations done)
                          (spawn (lambda ()
                                   (for-each (lambda (o) (let ((r (run-operation o channels))) (set-car! done (cons r (car done)))))
                                             operations))))
                        (cdr program) done)
              done))
          (let ((result (check-schedules thunk 'quiet #t 'leave-threads #t 'limit limit 'seconds 600
                          'expect (lambda (done)
                                    (let ((s (show (map car done))))
                                      (set! runs (+ runs 1))
                                      (table-set! found s #t)
                                      (table-has? allowed s))))))
            (if (< runs limit) (set! complete (+ complete 1)))
            (set! possible (+ possible (table-count allowed)))
            (set! reached (+ reached (table-count found)))
            (if (not (eq? result #t))
                (begin (set! failures (+ failures 1))
                       (print "FAILED " i ": " program)
                       (print "  " result)
                       (print "  allowed: " (table-keys allowed))
                       (check-schedules thunk 'leave-threads #t 'limit limit 'seconds 600
                                        'expect (lambda (done) (table-has? allowed (show (map car done)))))))))
        (loop (+ i 1)))))
(print "channels: " count " programs, " complete " of them under all schedules; " reached " of " possible
       " possible outcomes seen; " failures " failures")
(exit (if (= failures 0) 0 1))
