;; tower profile [-o file] program.scm argument ...; and ,profile expression in the REPL
;;
;; Where does a program spend its time? After each tick of processor time (1 to 10 ms,
;; as the system likes), it calls us at the next space test (%on-signal, in
;; runtime/c/control.c), and we look at the stack. The code is the same as always, and does not slow down; but
;; its description knows more, as we ask for lines: see mark-line in expand.scm.
;;
;; A procedure without tests, one that neither allocates nor calls nor loops,
;; appears as part of what runs next: mostly its caller. So does the collector. In
;; the same way, time belongs to the line of the latest call, or of the loop.

;; All stacks seen, as a tree. info: the description of a procedure, as in lib/debug.scm. Those
;; from compiled code have one more field, the line of the call or loop, for the places where it is
;; known. own: how many samples ended here? called: nodes.
(define-record node info own called)
(define all-stacks (make-node #f 0 '()))

(define-record lock taken?)              ; for one sample at a time
(define profile-lock (make-lock #f))

(define frame-limit 500)                 ; look at no more frames, for each sample

(define (sample ticks)
  (when (%record-cas! profile-lock 1 #f #t)
    (let loop ((node all-stacks) (l (running-procedures (call/cc (lambda (k) k)))))
      (if (pair? l)
          (loop (called-node node (car l)) (cdr l))
          (set-node-own! node (+ (node-own node) ticks))))
    (set-lock-taken?! profile-lock #f)))

(define (called-node node info)
  (or (find (lambda (n) (eq? (node-info n) info)) (node-called node))
      (let ((new (make-node info 0 '())))
        (set-node-called! node (cons new (node-called node)))
        new)))

(define cut-off (vector '... '() '() #f #f))        ; in place of the frames beyond the limit

;; The descriptions of the procedures on the stack, outermost first; without us, and from
;; src/run.scm or src/repl.scm on, which started it.
(define (running-procedures k)
  (define (from? info files) (and (vector-ref info 3) (any (lambda (file) (string-prefix? file (vector-ref info 3))) files)))
  (let loop ((k (vector-ref (%closure-parts k) 1)) (i 0) (n frame-limit) (call #f) (l '()))
    (let* ((f (%stack-frame k i)) (place (and f (vector-ref f 0))) (info (outermost place))
           (seen (and info %disguised-frame (%disguised-frame f call))))     ; of an evaluated procedure?
      (define (next call l) (loop (vector-ref f 3) (vector-ref f 2) (- n 1) call l))
      (cond ((= n 0) (cons cut-off l))
            ((or (not f) (and (vector? info) (from? info '("src/run.scm" "src/repl.scm")))) l)
            ((pair? seen) (next (car seen) (cons (frame-info (cdr seen)) l)))
            (seen (next call l))
            ((and (vector? info) (not (from? info '("src/profile.scm")))) (next #f (with-inlined place l)))
            (else (next #f l))))))

;; A place in the code can be in procedures that have been inlined: see lib/debug.scm. Or it is something else, such as #f.
(define (outermost place) (if (and (vector? place) (= (vector-length place) 2)) (outermost (vector-ref place 1)) place))
(define (with-inlined place l)           ; the descriptions of these, too, in front of l, outermost first
  (if (= (vector-length place) 2) (with-inlined (vector-ref place 1) (cons (vector-ref place 0) l)) (cons place l)))

(define (start-profile!)
  (set! all-stacks (make-node #f 0 '()))
  (%on-signal 1 sample))
(define (stop-profile!) (%on-signal 1 #f))

;; ---- Reports ----------------------------------------------------------------------------------

(define (info-name info)
  (let ((name (symbol->string (or (vector-ref info 0) 'lambda))))
    (if (vector-ref info 3) (string-append name " (" (vector-ref info 3) ")") name)))
(define (info-line info)                 ; or #f
  (or (and (> (vector-length info) 5) (vector-ref info 5)) (vector-ref info 3)))

(define (all-samples node) (fold-left (lambda (n c) (+ n (all-samples c))) (node-own node) (node-called node)))

;; What we know about something: in how many samples was it the one running, and in how many was it
;; on the stack? open?: are we counting inside of it? It may be there several times.
(define-record entry key own all open?)

;; All samples by (key info), a string or #f.
(define (entries key)
  (define table (make-table))
  (define (entry-of node)
    (let ((k (key (node-info node))))
      (and k (or (table-ref table k #f)
                 (let ((e (make-entry k 0 0 #f))) (table-set! table k e) e)))))
  (define (count! node)                  ; returns the number of samples in it
    (let* ((e (entry-of node)) (outer? (and e (not (entry-open? e)))))
      (if outer? (set-entry-open?! e #t))
      (let ((n (fold-left (lambda (n c) (+ n (count! c))) (node-own node) (node-called node))))
        (if e (set-entry-own! e (+ (entry-own e) (node-own node))))
        (if outer? (begin (set-entry-open?! e #f) (set-entry-all! e (+ (entry-all e) n))))
        n)))
  (for-each count! (node-called all-stacks))
  (map cdr (table->list table)))

(define (show-profile port)
  (define samples (all-samples all-stacks))
  (define (put . l) (for-each (lambda (s) (write-string s port)) l))
  (define (percent n)                    ; with one decimal
    (let* ((n (quotient (* 1000 n) samples)) (s (number->string (quotient n 10))))
      (string-append (make-string (max 0 (- 5 (string-length s))) 32) s "." (number->string (remainder n 10)) "%")))
  (define (before? a b)
    (or (> (entry-own a) (entry-own b))
        (and (= (entry-own a) (entry-own b))
             (or (> (entry-all a) (entry-all b))
                 (and (= (entry-all a) (entry-all b)) (string<? (entry-key a) (entry-key b)))))))
  (define (show title key text)
    (let ((l (sort (filter (lambda (e) (>= (* 200 (entry-all e)) samples)) (entries key)) before?)))
      (put "\n    own    all  " title "\n")
      (for-each (lambda (e) (put (percent (entry-own e)) (percent (entry-all e)) "  " (entry-key e) (text (entry-key e)) "\n"))
                (list-head l (min 25 (length l))))))
  (if (= samples 0) (put "\nno samples: this took only a few milliseconds\n")
      (begin
        (put "\n" (number->string samples) (if (= samples 1) " sample\n" " samples\n"))
        (show "procedure" info-name (lambda (key) ""))
        (show "line" info-line (source-reader)))))

;; A procedure that returns the text of the line "file:12", if we can find it. The names of files
;; in modules are relative to the directory of the module.
(define (source-reader)
  (define files '())                     ; ((name . lines) ...)
  (define (lines file)
    (let ((known (assoc file files)))
      (if known (cdr known)
          (let ((l (or (any lines-of (map (lambda (u) (string-append (directory-of (unit-path u)) file)) (used-units)))
                       (lines-of file) '())))
            (set! files (cons (cons file l) files))
            l))))
  (define (lines-of path) (if (file-exists? path) (string-split (read-file path) #\newline) #f))
  (define (trim s) (if (string-prefix? " " s) (trim (substring s 1 (string-length s))) s))
  (lambda (place)
    (let* ((number (last (string-split place #\:)))
           (file (substring place 0 (- (string-length place) (string-length number) 1)))
           (l (lines (cond ((string-prefix? "lib/" file) (string-append library-directory "../" file))
                            ((string-prefix? "library/" file) (string-append library-directory (file-name-of file)))
                            (else file))))
           (n (or (string->number number) 0)))
      (if (<= 1 n (length l)) (string-append ": " (shortened (trim (list-ref l (- n 1))) 60)) ""))))
(define (shortened s n) (if (> (string-length s) n) (string-append (substring s 0 (- n 3)) "...") s))

;; One line for each stack, as many tools want it: outer;inner 12. The line numbers are those of
;; the calls, not of the procedures.
(define (write-stacks port)
  (define (name info)
    (let ((line (info-line info)) (name (symbol->string (or (vector-ref info 0) 'lambda))))
      (string-join (string-split (if line (string-append name " (" line ")") name) #\;) ",")))
  (define table (make-table))            ; places on the same line may be several nodes
  (define order '())
  (let walk ((node all-stacks) (path ""))
    (if (> (node-own node) 0)
        (begin (if (not (table-ref table path #f)) (set! order (cons path order)))
               (table-set! table path (+ (node-own node) (table-ref table path 0)))))
    (for-each (lambda (n) (walk n (if (string=? path "") (name (node-info n)) (string-append path ";" (name (node-info n))))))
              (node-called node)))
  (for-each (lambda (path) (write-string (string-append (if (string=? path "") "?" path) " " (number->string (table-ref table path 0)) "\n") port))
            (reverse order)))

;; ---- tower profile -----------------------------------------------------------------------------

;; Like run, a procedure that runs a program.
(define (profiler run)
  (define (start path arguments report)
    (set! mark-line mark-call)
    (set! leaves? #f)
    (at-exit (lambda () (stop-profile!) (flush-output stdout) (report)))
    (set! on-start start-profile!)
    (run path arguments))
  (lambda (path arguments)
    (if (and (string=? path "-o") (pair? arguments) (pair? (cdr arguments)))
        (start (cadr arguments) (cddr arguments)
               (lambda () (let ((port (open-output-file (car arguments)))) (write-stacks port) (close-output-port port))))
        (start path arguments (lambda () (show-profile stderr))))))
