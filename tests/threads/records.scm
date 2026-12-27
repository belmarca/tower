;; Raw doubles in records (docs/FLONUMS.md) and the collector: doubles whose bits are those
;; of pointers to live objects, of headers, or of the marks that a collection leaves, while several processors allocate, copy and write. Whoever takes them for
;; values changes them, or follows them to nowhere. See run.sh.
(define-host (bits-as-double (x any)) double (c "bits_to_double(x)"))

(define failures 0)
(define (check name good?)
  (if (not good?) (begin (set! failures (+ failures 1)) (print "FAILED: " name))))
(define (same-double? a b) (and (= (flonum-high a) (flonum-high b)) (= (flonum-low a) (flonum-low b))))

;; Nothing but flonums is stored in x, y, z, p, q, r and it. (`tower -c' puts the places of the raw ones into the C code: see run.sh.)
(define-record mixed before x middle y z after)
(define-record pure p q r)
(define-record one it)
(define (sure-flonum x) (if (flonum? x) x (begin (print "not a flonum: " x) (exit 1))))

;; Headers of each kind, with a small count and a large one; and a word that says "moved".
(define looks-like-header
  (append-map (lambda (kind) (list (make-flonum 0 (+ (* 3 65536) (* 256 kind) 13)) (make-flonum 65535 (+ (* 256 kind) 13))))
              '(1 2 3 4 5 6 7 16 17 18 19 20)))
(define looks-moved (list (make-flonum 0 #x65) (make-flonum #x7F #xFFFFFF65)))

;; What looks like pointers changes with each collection: so make it again, from objects that stay alive.
(define (looks-like-pointers objects) (map bits-as-double objects))
(define (some-objects i) (list (cons i i) (vector i i) (string-append "a" (number->string i)) (make-one 1.5) (lambda () i)))
(define (strange objects) (list->vector (append looks-like-header looks-moved (looks-like-pointers objects) '(0.0 -0.0 1.5 1e300 1e-300))))

;; ---- Small records. What the doubles must be is kept as two fixnums.
(define (halves d) (cons (flonum-high d) (flonum-low d)))
(define (is? d halves) (and (= (flonum-high d) (car halves)) (= (flonum-low d) (cdr halves))))

(define (make-some n v)                  ; ((mixed pure one . halves) ...)
  (let ((size (vector-length v)))
    (map (lambda (i)
           (let ((a (sure-flonum (vector-ref v (remainder i size)))) (b (sure-flonum (vector-ref v (remainder (+ i 7) size))))
                 (c (sure-flonum (vector-ref v (remainder (* 5 i) size)))))
             (vector (make-mixed (list i) a (vector i) b c (number->string i)) (make-pure c a b) (make-one b)
                     (halves a) (halves b) (halves c) i)))
         (iota n))))
(define (good? e)
  (let ((m (vector-ref e 0)) (p (vector-ref e 1)) (o (vector-ref e 2)) (a (vector-ref e 3)) (b (vector-ref e 4)) (c (vector-ref e 5)) (i (vector-ref e 6)))
    (and (is? (mixed-x m) a) (is? (mixed-y m) b) (is? (mixed-z m) c) (is? (pure-p p) c) (is? (pure-q p) a) (is? (pure-r p) b) (is? (one-it o) b)
         (equal? (mixed-before m) (list i)) (equal? (mixed-middle m) (vector i)) (equal? (mixed-after m) (number->string i)))))
(define (all? f l) (or (null? l) (and (f (car l)) (all? f (cdr l)))))

(define (small-records rounds)
  (let loop ((i 0) (old '()))
    (if (< i rounds)
        (let* ((objects (some-objects i)) (new (make-some 200 (strange objects))))
          (check 'new (all? good? new))
          (check 'old (all? good? old))
          (check 'objects (and (equal? (car objects) (cons i i)) (= ((list-ref objects 4)) i)))
          (loop (+ i 1) (if (= (remainder i 4) 0) new old))))))    ; some survive several collections

;; ---- One thread writes what others read: they see one of the two values, never a mixture.
(define (written-while-read rounds)
  (let* ((a (make-flonum #x7F #xFFFFFF65)) (b (make-flonum 3 (+ 65536 768 13))) (r (make-mixed 'before a 'middle b a 'after)) (going (vector #t)))
    (define (either? d) (or (same-double? d a) (same-double? d b)))
    (let ((readers (map (lambda (k)
                          (spawn (lambda ()
                                   (let loop ((n 0) (kept '()))
                                     (if (or (vector-ref going 0) (< n 100))
                                         (if (and (either? (mixed-x r)) (either? (mixed-y r)) (either? (mixed-z r)))
                                             (loop (+ n 1) (if (< (length kept) 20) (cons (make-one (mixed-y r)) kept) '()))
                                             #f)
                                         #t)))))
                        (iota 4)))
          (writer (spawn (lambda ()
                           (do ((i 0 (+ i 1))) ((= i rounds))
                             (let ((d (if (= (remainder i 2) 0) a b))) (set-mixed-x! r d) (set-mixed-y! r d) (set-mixed-z! r d))
                             (if (= (remainder i 100) 0) (make-vector 1000 i)))
                           (vector-set! going 0 #f)))))
      (thread-join writer)
      (for-each (lambda (t) (check 'read (thread-join t))) readers)
      (check 'fields (equal? (list (mixed-before r) (mixed-middle r) (mixed-after r)) '(before middle after))))))

(define scale (if (null? (command-line)) 1 (string->number (car (command-line)))))
(for-each thread-join
  (append (map (lambda (i) (spawn (lambda () (small-records (* 25 scale))))) (iota 6))
          (list (spawn (lambda () (written-while-read (* 20000 scale)))))))
(print (if (= failures 0) "ok: records with raw doubles" "FAILURES"))
(exit (if (= failures 0) 0 1))
