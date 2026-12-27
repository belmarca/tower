;; Procedures that also have a leaf (docs/DIRECT.md), in all the situations where it has to stop, and the usual call is
;; made: errors, flonums that need a box, allocation, calls, interrupts, a full heap. Then everything that it did is done again, so
;; nothing may have changed before. Prints nothing but the last line if good.

(define (size-argument default)
  (let ((args (command-line))) (if (null? args) default (string->number (car args)))))

(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1)) (write (list name 'got got 'wanted wanted)) (newline))))
(define (message thunk) (try thunk condition->string))

;; Values that the compiler does not know.
(define numbers (map string->number '("0" "3" "2.5" "1e300" "1152921504606846975")))
(define zero (car numbers))
(define three (cadr numbers))
(define half (caddr numbers))
(define huge (list-ref numbers 3))
(define greatest (list-ref numbers 4))
(define turns (size-argument 100000))
;; f for 0 ... n - 1, in a loop: there leaves are called.
(define (sum-of f n) (let loop ((i 0) (s 0)) (if (= i n) s (loop (+ i 1) (+ s (f i))))))

;; A procedure that is too long to be inlined, but not on the ways that it goes.
(define other 'other)
(define-macro (define-long head . body)
  `(define ,head
     (if (eq? ,(cadr head) 'never)
         (or ,@(map (lambda (s) `(eq? other ',s)) '(s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 s16 s17 s18 s19 s20)))
         (begin ,@body))))

;; ---- Changes happen once: each of these does something, and then or before may have to stop.
(define count 0)
(define log '())
(define-long (count! x)                       ; the change first: an error after it
  (set! count (+ count 1))
  (cond ((eq? x 'a) 1) ((eq? x 'b) 2) ((eq? x 'c) 3) ((eq? x 'd) 4) ((eq? x 'e) 5) (else (car x))))
(define-long (count-pairs! x)                 ; checks first
  (cond ((null? x) 0) ((eq? x 'a) 1) ((eq? x 'b) 2) ((symbol? x) 3) (else (car x) (set! count (+ count 1)) (cdr x))))
(define-long (count-in! v i x)                ; two changes, the second can fail
  (vector-set! v i (+ 1 (vector-ref v i)))
  (cond ((eq? x 'a) 1) ((eq? x 'b) 2) ((eq? x 'c) 3) ((eq? x 'd) 4) (else (vector-set! v x 7) 5)))
(define-long (count-and-note! x)              ; then it allocates
  (set! count (+ count 1))
  (cond ((eq? x 'a) 1) ((eq? x 'b) 2) ((eq? x 'c) 3) ((eq? x 'd) 4) (else (set! log (cons x log)) 5)))
(define (counts f . xs)                  ; the results or messages, and how much the counter has grown
  (set! count 0)
  (let ((results (let loop ((l xs) (r '())) (if (null? l) (reverse r) (loop (cdr l) (cons (message (lambda () (f (car l)))) r))))))
    (list results count)))
(define (car-message x) (message (lambda () (car x))))
(check 'count (counts (lambda (x) (+ 0 (count! x))) 'a 'e '(6) 'z) (list (list 1 5 6 (car-message 'z)) 4))
(check 'count-pairs (counts (lambda (x) (cons (count-pairs! x) 1)) '() '(1 . 2) 'z 5) (list (list '(0 . 1) '(2 . 1) '(3 . 1) (car-message 5)) 1))
(define v (make-vector 3 0))
(check 'count-in
       (list (count-in! v 0 'a) (count-in! v 0 2) (string? (message (lambda () (+ 1 (count-in! v 0 3))))) (string? (message (lambda () (+ 1 (count-in! v 3 0))))) v)
       '(1 5 #t #t #(3 0 7)))
(check 'count-and-note (list (counts (lambda (x) (+ 0 (count-and-note! x))) 'a 5 6 'd) log) '(((1 5 5 4) 4) (6 5)))
(define (count-all l) (let loop ((l l) (s 0)) (if (pair? l) (loop (cdr l) (+ s (count-and-note! (car l)))) s)))
(set! count 0) (set! log '())
(check 'count-all (list (count-all '(a 1 b 2 c 3 d)) count log) '(25 7 (3 2 1)))

;; A test that changes something: a second try would find it done.
(define-record door open?)
(define-long (claim x door) (if (%record-cas! door 1 #f #t) (if (eq? x 'quick) 'mine (list x 'mine)) 'taken))
(define (claims x) (let loop ((i 0) (door (make-door #f)) (l '())) (if (= i 4) l (loop (+ i 1) (if (= i 1) (make-door #f) door) (cons (claim x door) l)))))
(check 'claims (list (claims 'quick) (claims 1)) '((taken mine taken mine) (taken (1 mine) taken (1 mine))))

;; A loop that needs longer than a time slice: the interrupt stops the leaf, and then the usual call must be made. There are interrupts
;; once there is another thread.
(define-long (spin n) (if (> n 0) (spin (- n 1)) 'done))
(define-long (spin-if n) (if (eq? n 'none) n (let ((x (spin n))) (list x x))))
(check 'spin (list (thread-join (spawn (lambda () (spin-if 'none)))) (spin-if 100000000)) '(none (done done)))

;; The same with an effect: its turns must not be made again.
(define-long (count-down! n) (if (> n 0) (let ((n (- n 1))) (set! count (+ count 1)) (count-down! n)) 'done))
(define-long (count-down-if n) (if (eq? n 'none) n (let ((x (count-down! n))) (list x count))))
(set! count 0)
(check 'count-down (list (count-down-if 'none) (count-down-if 100000000)) '(none (done 100000000)))

;; The effect is that of another leaf, and then there is an error.
(define-long (note! x) (set! count (+ count 1)) x)
(define-long (note-and-take x) (note! x) (car x))
(define-long (take-if x) (if (eq? x 'none) x (let ((y (note-and-take x))) (list y y))))
(set! count 0)
(check 'note-and-take (list (take-if '(1)) (try (lambda () (take-if 5)) (lambda (c) 'error)) count) '((1 1) error 2))

;; After the effect, a double may need a box (1e300 does).
(define-long (note-and-halve x) (if (flonum? x) (let ((y (* x .5))) (set! count (+ count 1)) y) x))
(define-long (halve-if x) (if (eq? x 'none) x (let ((y (note-and-halve x))) (list y y))))
(set! count 0)
(check 'note-and-halve (list (halve-if 3.) (halve-if 1e300) count) '((1.5 1.5) (5e299 5e299) 2))

;; ---- Numbers: not both fixnums, overflow, flonums that need a box
(define-long (step x y) (cond ((< x y) (+ x 1)) ((= x y) (- x 1)) (else (* x y))))
(define (steps x y) (let loop ((i 0) (s '())) (if (= i 3) s (loop (+ i 1) (cons (step x y) s)))))
(check 'step (map (lambda (p) (car (steps (car p) (cdr p)))) (list (cons zero three) (cons three three) (cons three half) (cons half three) (cons huge half)))
       (list 1 2 7.5 3.5 (* huge half)))
(check 'step-error (message (lambda () (steps three 'a))) (message (lambda () (< three (car '(a))))))
(check 'step-overflow (message (lambda () (car (steps greatest greatest)))) (- greatest 1))
(define-long (twice x) (if (< x 0) (- 0 x) (+ x x)))
(check 'twice-overflow (message (lambda () (sum-of (lambda (i) (twice greatest)) 1))) (message (lambda () (+ greatest greatest))))
(define cell (vector 0 0))
(define-long (keep! x) (let ((y (* x 2.))) (if (< y 0) (vector-set! cell 1 0)) (vector-set! cell 0 y) y))      ; the change after the box
(check 'keep (list (+ 1 (keep! half)) (= (keep! huge) (* 2 huge)) (= (vector-ref cell 0) (* 2 huge))) '(6. #t #t))
(define (floating n) (let loop ((i 0) (x 1.)) (if (= i n) x (loop (+ i 1) (+ x (twice (* x .5)))))))
(check 'floating (floating 10) 1024.)
(check 'floating-far (floating 1020) (let loop ((i 0) (x 1.)) (if (= i 1020) x (loop (+ i 1) (* 2 x)))))

;; ---- Loops in leaves: each interrupt ends one, and the usual call goes on
(define-long (index x l) (let loop ((l l) (i 0)) (cond ((null? l) #f) ((eq? (car l) x) i) (else (loop (cdr l) (+ i 1))))))
(define letters '(a b c d e f g h i j k l m n o p q r s t u v w x y z))
(define (indices n) (let loop ((i 0) (s 0)) (if (= i n) s (loop (+ i 1) (+ s (index 'z letters))))))
(check 'index (list (indices turns) (index 'none letters) (car-message 5) (message (lambda () (index 'a 5)))) (list (* 25 turns) #f (car-message 5) (car-message 5)))
(define ticks 0)
(define finished #f)
(define helpers
  (map (lambda (k) (spawn (lambda () (let loop () (if (not finished) (begin (set! ticks (+ ticks 1)) (loop))))))) '(1 2 3)))
(check 'index-with-threads (indices turns) (* 25 turns))
(set! finished #t)

;; ---- Closures, leaves in leaves, and one that is not to be called by itself
(define (make-between low high) (lambda (x) (and (<= low x) (<= x high))))
(define (count-between low high n)
  (define-long (between? x) (and (<= low x) (<= x high) (not (eq? x three)) (or (= x low) (= x high) (< low x))))
  (let loop ((i 0) (c 0) (l '())) (if (= i n) (list c (length l)) (loop (+ i 1) (if (between? i) (+ c 1) c) (if (between? (- i 1)) (cons i l) l)))))
(check 'between (list (count-between 2 5 10) (count-between 2. 5 10) ((make-between 1 2) 2)) '((3 3) (3 3) #t))
(define-long (first x) (if (pair? x) (car x) 0))
(define-long (second x) (if (pair? x) (first (cdr x)) 1))
(define-long (third x) (if (pair? x) (second (cdr x)) 2))
(define-long (fourth x) (if (pair? x) (third (cdr x)) 3))
(define-long (fifth x) (if (pair? x) (fourth (cdr x)) 4))
(check 'leaves-in-leaves (map (lambda (l) (list (first l) (second l) (third l) (fourth l) (fifth l))) '((1 2 3 4 5) (1 2) () (1 2 3 . 4)))
       '((1 2 3 4 5) (1 2 0 1 2) (0 1 2 3 4) (1 2 3 0 1)))
(define (even-length? l) (or (null? l) (odd-length? (cdr l))))
(define (odd-length? l) (and (pair? l) (even-length? (cdr l))))
(check 'mutual (list (even-length? letters) (odd-length? letters) (even-length? (cdr letters))) '(#t #f #f))

;; ---- A loop that allocates, with calls that sometimes stop: a full heap, and frames
(define-long (sometimes x) (cond ((eq? x 5) (list x x)) ((eq? x 6) #f) ((eq? x 7) (vector x)) (else x)))
(define (mixed n)
  (let loop ((i 0) (k 0) (l '()))
    (if (= i n) (list (length l) (car l))
        (loop (+ i 1) (if (= k 9) 0 (+ k 1)) (let ((x (sometimes k))) (if x (cons x l) l))))))
(check 'mixed (mixed 100008) (list 90007 '#(7)))
(define (deep n) (if (= n 0) '() (let ((x (sometimes (index 'f letters)))) (cons x (deep (- n 1))))))
(check 'deep (let ((l (deep 20000))) (list (length l) (list-ref l 10000))) '(20000 (5 5)))

;; ---- Leaves of the library, on the ways where they stop
(check 'library
       (list (assq 'b '((a . 1) (b . 2))) (memv 2.5 (list 1 half 3)) (length '(1 2 3)) (string? (message (lambda () (length '(1 . 2))))) (string? (message (lambda () (assq 'c '((a . 1) . 5)))))
             (list? '(1 2 . 3)) (equal? "ab" (string-append "a" "b")))
       '((b . 2) (2.5 3) 3 #t #f #f #t))

(if (= failures 0) (begin (display "leaves: ok") (newline)) (exit 1))
