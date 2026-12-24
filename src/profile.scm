;; tower profile program.scm argument ...
;;
;; Where does a program spend its time? For each millisecond of processor time, the
;; system calls us at the next space test (%on-signal, in runtime/c/control.c), and
;; we look at the stack. The program is compiled as always, and does not slow down.
;;
;; A procedure without tests, one that neither allocates nor calls nor loops,
;; appears as part of what runs next: mostly its caller. So does the collector.

;; What we know about a procedure: in how many samples was it the one running, and in
;; how many was it on the stack? last: the sample that counted it most recently.
(define-record profiled info own all last)

(define samples 0)
(define procedures '())                  ; ((info . profiled) ...)
(define-record lock taken?)              ; for one sample at a time
(define profile-lock (make-lock #f))

(define frame-limit 500)                 ; look at no more frames, for each sample

(define (sample ticks)
  (when (%record-cas! profile-lock 1 #f #t)
    (set! samples (+ samples ticks))
    (let loop ((l (running-procedures (call/cc (lambda (k) k)))) (first? #t))
      (when (pair? l)
        (let ((p (procedure-profile (car l))))
          (if first? (set-profiled-own! p (+ (profiled-own p) ticks)))
          (when (not (eq? (profiled-last p) samples))       ; it may be there several times
            (set-profiled-last! p samples)
            (set-profiled-all! p (+ (profiled-all p) ticks))))
        (loop (cdr l) #f)))
    (set-lock-taken?! profile-lock #f)))

(define (procedure-profile info)
  (define (same? p)                      ; the compiler may have made several from one
    (let ((other (profiled-info p)))
      (and (eq? (vector-ref info 0) (vector-ref other 0)) (equal? (vector-ref info 3) (vector-ref other 3)))))
  (let ((known (assq info procedures)))
    (if known (cdr known)
        (let ((p (or (find same? (map cdr procedures)) (make-profiled info 0 0 #f))))
          (set! procedures (cons (cons info p) procedures))
          p))))

;; The descriptions #(name parameters captured position source) of the procedures on
;; the stack, innermost first; without us, and up to src/run.scm, which started it.
(define (running-procedures k)
  (define (from? info file) (and (vector-ref info 3) (string-prefix? file (vector-ref info 3))))
  (let loop ((k (vector-ref (%closure-parts k) 1)) (i 0) (n frame-limit) (l '()))
    (let* ((f (if (= n 0) #f (%stack-frame k i))) (info (if f (vector-ref f 0) #f)))
      (cond ((or (not f) (and info (from? info "src/run.scm"))) (reverse l))
            ((eq? (vector-ref f 1) #t) (loop (vector-ref f 3) (vector-ref f 4) n l))
            (else (loop k (vector-ref f 2) (- n 1)
                        (if (and info (not (from? info "src/profile.scm"))) (cons info l) l)))))))

(define (all-profiles)                   ; each once
  (let loop ((l procedures) (acc '()))
    (cond ((null? l) acc) ((memq (cdar l) acc) (loop (cdr l) acc)) (else (loop (cdr l) (cons (cdar l) acc))))))

(define (show-profile)
  (define (column x width) (let ((s (number->string x))) (string-append (make-string (max 0 (- width (string-length s))) 32) s)))
  (define (percent n)                    ; with one decimal
    (let ((n (quotient (* 1000 n) samples)))
      (string-append (column (quotient n 10) 5) "." (number->string (remainder n 10)) "%")))
  (define (line p)
    (let ((info (profiled-info p)))
      (string-append (percent (profiled-own p)) (percent (profiled-all p)) "  "
                     (symbol->string (or (vector-ref info 0) 'lambda))
                     (if (vector-ref info 3) (string-append " (" (vector-ref info 3) ")") "") "\n")))
  (%on-signal 1 #f)
  (flush-output stdout)
  (if (= samples 0) (write-string "\nno samples: the program took less than a millisecond\n" stderr)
      (let ((l (sort (filter (lambda (p) (>= (* 200 (profiled-all p)) samples)) (all-profiles))
                     (lambda (a b) (or (> (profiled-own a) (profiled-own b))
                                       (and (= (profiled-own a) (profiled-own b)) (> (profiled-all a) (profiled-all b))))))))
        (write-string (string-append "\n" (number->string samples) " ms of processor time, "
                                     (number->string (%gc-count)) " collections\n    own    all  procedure\n") stderr)
        (for-each (lambda (p) (write-string (line p) stderr)) (list-head l (min 25 (length l)))))))

;; Like run, a procedure that runs a program.
(define (profiler run)
  (lambda (path arguments)
    (at-exit show-profile)
    (set! on-start (lambda () (%on-signal 1 sample)))
    (run path arguments)))
