;; For the generational collector (docs/GENERATIONS.md): old objects of every kind that are changed to point to new ones, in every way that
;; there is, by several threads, with garbage in between. What each place should hold is known. The argument scales the amount of work (1).
;; With the other collector it is a test, too.
(define-host (bits-as-double (x any)) double (c "bits_to_double(x)"))

(define scale (if (pair? (command-line)) (string->number (car (command-line))) 1))
(define-record box value other)
(define size 60)                         ; of each kind, for each thread
(define threads 6)
(define shared (make-vector (* (+ threads 1) 20000) #f))       ; a large object: not copied
(define-macro (constant-vector n) `(quote ,(make-vector n #f)))
(define constant (constant-vector 600))  ; size for each thread: static data, outside of the heap

;; A record with so many raw doubles that a card starts among them; and all of them look like pointers, headers, or the mark of an
;; object that has moved.
(define-macro (define-wide n)
  (let ((fields (map (lambda (i) (string->symbol (string-append "d" (number->string i)))) (iota n))))
    `(begin
       (define-record wide value ,@fields last)
       (define (new-wide i) (make-wide #f ,@(map (lambda (k) `(strange (+ i ,k))) (iota n)) i))
       (define (wide-doubles w) (list ,@(map (lambda (f) `(,(string->symbol (string-append "wide-" (symbol->string f))) w)) fields))))))
(define pointed-to (list (cons 1 2) (vector 1 2 3) (lambda () pointed-to) "string"))
(define strange-doubles
  (list->vector (append (map (lambda (x) (bits-as-double x)) pointed-to)
                        (list (make-flonum 0 (+ (* 3 65536) 256 13)) (make-flonum 65535 (+ (* 256 17) 13)) (make-flonum #x7F #xFFFFFF65)))))
(define (strange i) (let ((x (vector-ref strange-doubles (remainder i 7)))) (if (flonum? x) x (error "not a flonum"))))
(define-wide 70)
(define (halves d) (cons (flonum-high d) (flonum-low d)))
(define (wide-good? w) (and (equal? (map halves (wide-doubles w)) (map (lambda (k) (halves (strange (+ (wide-last w) k)))) (iota 70)))))

;; What we store: a value made of new objects of all sorts, and how to recognize it. The closures refer to each other, so they are completed after
;; all of them have been made.
(define (new-value n)
  (letrec ((even (lambda (i) (if (= i 0) n (odd (- i 1))))) (odd (lambda (i) (if (= i 0) (- n) (even (- i 1))))))
    (list n (vector n (number->string n)) (* 1e300 (+ n 1)) even)))
(define (good? x n)
  (and (pair? x) (eq? (car x) n) (eq? (vector-ref (cadr x) 0) n)
       (equal? (vector-ref (cadr x) 1) (number->string n))
       (= (caddr x) (* 1e300 (+ n 1))) (eq? ((cadddr x) 4) n) (eq? ((cadddr x) 3) (- n))))

;; Each kind of place is a pair of procedures, to read and to write.
(define (new-cell) (let ((x #f)) (cons (lambda () x) (lambda (v) (set! x v)))))
(define-macro (reads-and-writes read write) `(cons (lambda () ,read) (lambda (v) ,write)))
(define (place kind thread i)
  (case kind
    ((0) (let ((p (cons #f #f))) (reads-and-writes (car p) (set-car! p v))))
    ((1) (let ((p (cons #f #f))) (reads-and-writes (cdr p) (set-cdr! p v))))
    ((2) (let ((o (make-vector 100 #f)) (k (remainder i 100))) (reads-and-writes (vector-ref o k) (vector-set! o k v))))
    ((3) (let ((b (make-box #f i))) (reads-and-writes (box-value b) (set-box-value! b v))))
    ((4) (new-cell))
    ((5) (let ((s (make-symbol "s"))) (set-symbol-value! s #f) (reads-and-writes (symbol-value s) (set-symbol-value! s v))))
    ((6) (let ((b (make-box #f i)))
           (reads-and-writes (box-value b) (if (not (%record-cas! b 1 (box-value b) v)) (error "compare and swap failed")))))
    ((7) (let ((k (+ (* thread 20000) (* i 331)))) (reads-and-writes (vector-ref shared k) (vector-set! shared k v))))
    ((8) (let ((k (+ (* thread size) i))) (reads-and-writes (vector-ref constant k) (vector-set! constant k v))))
    ;; The only way to the value is through the stack of a continuation.
    ((9) (let ((b (make-box #f i)))
           (reads-and-writes (let ((k (box-value b))) (if k (call/cc (lambda (return) (k return))) #f))
                             (let ((return (call/cc (lambda (out) (call/cc (lambda (k) (set-box-value! b k) (out #f)))))))
                               (if return (return v))))))
    ((10) (let ((w (new-wide i))) (reads-and-writes (begin (if (not (wide-good? w)) (error "raw doubles have changed")) (wide-value w)) (set-wide-value! w v))))
    ;; loops, which the compiler makes into others (src/counted.scm); one that begins somewhere in the vector
    ((11) (let ((o (make-vector 300 #f))) (reads-and-writes (vector-ref o (remainder (* i 7) 300)) (do ((k 0 (+ k 1))) ((>= k 300)) (vector-set! o k v)))))
    ((12) (let ((o (make-vector 150 #f))) (reads-and-writes (vector-ref o (remainder i 150)) (vector-fill! o v))))
    ((13) (let ((o (make-vector 40 #f)) (k (remainder i 30))) (reads-and-writes (vector-ref o (+ k 1)) (vector-copy! o k (vector i v 1) 0 3))))
    ;; tables: strings as keys, and objects known by their addresses, which change
    ((14) (let ((t (make-table)) (key (number->string i))) (reads-and-writes (table-ref t key #f) (table-set! t (string-append key "") v))))
    ((15) (let ((t (make-table)) (key (list i))) (reads-and-writes (let ((found (table-ref t (box-value (table-ref t 'box (make-box key 0))) #f))) found)
                                                                   (begin (table-set! t (list i) 0) (table-set! t key v)))))
    ((16) (let ((p (make-parameter #f))) (reads-and-writes (p) (parameterize ((p v)) (let ((inside (p))) (allocate 50) (set! p (make-parameter inside)))))))
    ;; a flonum that needs a box, stored as a double and as a word
    ((17) (let ((o (make-vector 5 #f)) (c (new-cell)))
            (reads-and-writes (let ((v ((car c)))) (if (and v (not (= (vector-ref o 3) (* 1e300 (+ (car v) 1))))) (error "a flonum has changed")) v)
                              (begin (vector-set! o 3 (* 1e300 (+ (car v) 1))) ((cdr c) v)))))
    ;; a thread that waits, and one that has ended
    ((18) (let ((c (new-channel)) (last #f))
            (reads-and-writes last (let ((t (spawn (lambda () (channel-receive! c))))) (allocate 30) (channel-send! c v) (set! last (thread-join t))))))))
(define kinds 19)
(define (allocate n) (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (cons (vector i i) l)) l)))

(define (work thread)
  (let* ((n (* kinds size))
         (places (list->vector (map (lambda (i) (place (remainder i kinds) thread (quotient i kinds))) (iota n))))
         (holds (make-vector n #f)))
    (define (check i)
      (let ((wanted (vector-ref holds i)) (x ((car (vector-ref places i)))))
        (if (not (if wanted (good? x wanted) (not x)))
            (begin (print "FAILED: kind " (remainder i kinds) ", wanted " wanted) (exit 1)))))
    (let loop ((step 0) (random (+ thread 1)))
      (if (< step (* 5000 scale))
          (let* ((random (bitwise-and (+ (* random 214013) 2531011) 1073741823)) (i (remainder (quotient random 64) n)))
            ((cdr (vector-ref places i)) (new-value step))
            (vector-set! holds i step)
            (check (remainder (quotient random 7) n))
            (loop (+ step 1) random))))
    (for-each check (iota n))
    #t))

;; A chain of deep stacks, captured again and again: with the generational collector the pieces that are left behind must go some day.
(define (deep n) (if (= n 0) (call/cc (lambda (k) (k 0))) (+ 1 (deep (- n 1)))))
(define (deep-often n) (let loop ((i 0)) (if (< i n) (begin (if (not (= (deep 20000) 20000)) (error "deep")) (loop (+ i 1))))))

;; A global variable whose value is changed, and a constant that is changed as well.
(define global #f)
(define (change-both n)
  (do ((i 0 (+ i 1))) ((= i n))
    (let* ((x (new-value i)) (kept (list 'other x)))
      (set-car! '(1 2 3) x) (set! global x)
      (allocate 5000)
      (if (not (and (eq? global (cadr kept)) (good? global i))) (error "a global variable is another object than before")))))

(work 0)
(deep-often (* 20 scale))
(change-both (* 20 scale))
(if (every (lambda (x) x) (parallel-map work (iota threads 1))) (print "ok: old objects that are changed"))
