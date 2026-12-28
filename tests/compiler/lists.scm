;; Lists built from the front (src/forwards.scm): recursion that conses onto its own result. Each shape exists twice: as the compiler sees it, and
;; with a procedure in place of cons that it does not know, so that this stays a recursion. Both must give the same, whatever happens in between:
;; continuations that are entered again, in any order, after the list has been returned and changed; exits, errors, threads,
;; collections, deep recursion. Prints nothing but the last line if good.

(define turns (let ((args (command-line))) (if (null? args) 100000 (string->number (car args)))))
(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1)) (write (list name 'got got 'wanted wanted)) (newline))))
(define hidden (make-vector 4 #f))
(vector-set! hidden 0 (lambda (a b) (cons a b)))

;; (shapes name (kons f l) body): name is a list of the two versions, procedures of f and l. In body, `cons' is kons.
(define-macro (shape name args . body)
  (define (with new x) (cond ((eq? x 'kons) new) ((pair? x) (cons (with new (car x)) (with new (cdr x)))) (else x)))
  `(define ,name (list (lambda ,args ,@(with 'cons body)) (let ((unknown (vector-ref hidden 0))) (lambda ,args ,@(with 'unknown body))))))

(shape mapped (f l) (define (loop l) (if (null? l) '() (kons (f (car l)) (loop (cdr l))))) (loop l))
(shape filtered (f l)
  (define (loop l) (cond ((null? l) (f 'end)) ((eq? 0 (remainder (f (car l)) 3)) (loop (cdr l))) (else (kons (car l) (loop (cdr l))))))
  (loop l))
(shape two (f l)                         ; two pairs, with something in between; the end is a call
  (define (loop l) (if (null? l) (list (f 1) 2) (kons (f (car l)) (kons (f 0) (loop (cdr l))))))
  (loop l))
(shape branches (f l)                    ; the pair comes first, then a test decides how it goes on
  (define (loop l)
    (if (pair? l) (kons (f (car l)) (if (even? (f 5)) (loop (cdr l)) (kons 'odd (let ((r (f 7))) (if (eq? r 70) 'dotted (loop (cdr l))))))) '()))
  (loop l))
(shape rest-first (f l)
  (define (loop l) (if (pair? l) (let ((x (f (car l)))) (let ((rest (loop (cdr l)))) (kons x rest))) '()))
  (loop l))
(shape tree (f l)                        ; one call at the end, one that is not
  (define (loop l) (if (pair? l) (kons (loop (car l)) (loop (cdr l))) (if (null? l) l (f l))))
  (loop (list l (reverse l) 3 (list l))))
(shape variables (f l)                   ; that change, and are captured by closures
  (define (loop l n m)
    (if (null? l) (list n m)
        (begin (set! n (+ n (f (car l)))) (kons (lambda () (set! n (+ n 1)) n) (loop (cdr l) m n)))))
  (map (lambda (x) (if (procedure? x) (list (x) (x)) x)) (loop l 1 2)))
(shape argument (f l)                    ; calls in the arguments of the recursion
  (define (loop l k) (if (null? l) k (kons (car l) (loop (cdr l) (f k)))))
  (loop l 4))
(define (small x) (if (fixnum? x) (remainder x 1000) 0))
(shape together (f l)                    ; two procedures that call each other: known, but for f
  (define (one l n) (if (pair? l) (kons (other (car l) n) (one (cdr l) (+ n 1))) '()))
  (define (other x n) (if (pair? x) (one x n) (if (even? n) (f x) (kons x (one '() n)))))
  (one (list l (list 1 l 2) l) 0))
(shape bindings (f l)                    ; variables in the arguments of the recursion, once `small' is inlined
  (define (loop l k) (if (null? l) k (kons (f k) (loop (cdr l) (small (+ k (car l)))))))
  (loop l 4))
(define globally
  (let ()
    (list (lambda (f l) (append-map (lambda (x) (list x (f x))) (filter (lambda (x) (f x)) (map f l))))
          (lambda (f l) (let ((unknown (vector-ref hidden 0)))
                          (define (mapped l) (if (null? l) '() (unknown (f (car l)) (mapped (cdr l)))))
                          (define (kept l) (if (null? l) '() (if (f (car l)) (unknown (car l) (kept (cdr l))) (kept (cdr l)))))
                          (define (both l) (if (null? l) '() (let ((x (list (car l) (f (car l))))) (unknown (car x) (unknown (cadr x) (both (cdr l)))))))
                          (both (kept (mapped l))))))))
(define all (list mapped filtered two branches rest-first tree variables argument together bindings globally))

;; ---- Continuations that are entered again ----------------------------------------------------------------

;; What happens is chosen at random, but the same for both versions. Of each list that is returned we keep a copy: later ones must not change it. Some we
;; change ourselves, as whoever gets a list may do that: the next one must not know.
(define (history version seed)
  (define (random n) (set! seed (remainder (+ (* seed 69069) 12345) 2147483648)) (remainder (quotient seed 65536) n))
  (define saved '())
  (define budget 10)
  (define returned '())                  ; ((list . its elements in a vector) ...)
  (define (element x)
    (case (random 6)
      ((0 1) (call/cc (lambda (k) (set! saved (cons k saved)) x)))
      ((2) (if (number? x) (* x 10) x))
      ((3) (vector-length (make-vector (random 50) x)))
      ((4) (call/cc (lambda (k) (k (+ 1 (call/cc (lambda (l) (set! saved (cons l saved)) 6)))))))
      (else (if (number? x) (+ x 1) x))))
  (define (numeric f) (lambda (x) (let ((y (f x))) (if (number? y) y (random 9)))))
  (define (flat x) (if (pair? x) (vector (flat (car x)) (flat (cdr x))) x))
  (define (change! l) (if (pair? l) (if (eq? 0 (random 3)) (begin (set-car! l 'changed) (if (eq? 0 (random 2)) (set-cdr! l (list 'cut)))) (change! (cdr l)))))
  (let ((l (version (numeric element) (iota (random 6)))))
    (if (eq? 0 (random 3)) (change! l))
    (set! returned (cons (cons l (flat l)) returned))
    (if (and (pair? saved) (> budget 0))
        (begin (set! budget (- budget 1))
               ((list-ref saved (random (length saved))) (+ 100 budget))))
    (check 'later-changed (map (lambda (e) (flat (car e))) (map (lambda (e) e) returned)) (map cdr returned))
    (map cdr returned)))

(do ((i 0 (+ i 1))) ((= i (quotient turns 100)))
  (for-each (lambda (s name)
              (let ((a (history (car s) i)) (b (history (cadr s) i))) (if (not (equal? a b)) (check (list name i) a b))))
            all '(mapped filtered two branches rest-first tree variables argument together bindings globally)))

;; The example of R7RS: as many lists as returns, none of them changed.
(let ((k #f) (n 0) (all '()))
  (let ((l (map (lambda (x) (call/cc (lambda (c) (if (= x 2) (set! k c)) x))) '(1 2 3))))
    (set! all (cons l all)) (set! n (+ n 1))
    (if (< n 4) (k (* n 100)))
    (check 'returns all '((1 300 3) (1 200 3) (1 100 3) (1 2 3)))))

;; ---- Long lists, errors, exits ----------------------------------------------------------------------------

(for-each
  (lambda (s)
    (let ((l (iota (* 10 turns))) (f (lambda (x) (if (eq? x 'end) '() (+ x 1)))))
      (check 'long (equal? ((car s) f l) ((cadr s) f l)) #t)))
  (list mapped filtered two rest-first))
(let ((l (iota turns)))                  ; a continuation for each element, never entered: it must not take the square of the time
  (check 'captured (equal? (map (lambda (x) (call/cc (lambda (k) (+ x 1)))) l) (map (lambda (x) (+ x 1)) l)) #t))
(define (message thunk) (try thunk condition->string))
(let ((n 0))
  (check 'error (message (lambda () ((car mapped) (lambda (x) (set! n (+ n 1)) (car x)) (list '(1) '(2) 3)))) (message (lambda () (car 3))))
  (check 'calls n 3)
  (check 'improper (string? (message (lambda () (map (lambda (x) x) '(1 2 . 3))))) #t))
(check 'exit (call/cc (lambda (k) ((car two) (lambda (x) (if (eq? x 3) (k 'out) x)) (iota 5)))) 'out)

;; ---- Threads that are interrupted in the middle, and go on on another processor ------------------------------------

(define (work i)
  (let loop ((n 0) (ok? #t))
    (if (= n (quotient turns 2000)) ok?
        (let ((l (iota (+ 200 i))))
          (define (f x) (if (eq? 0 (remainder x 17)) (thread-yield)) (if (eq? x 50) (call/cc (lambda (k) x)) x))
          (loop (+ n 1) (and ok? (equal? ((car mapped) f l) l) (equal? (append l l) ((car filtered) (lambda (x) (if (eq? x 'end) l 1)) l))))))))
(check 'threads (map thread-join (map (lambda (i) (spawn (lambda () (work i)))) (iota 20))) (map (lambda (i) #t) (iota 20)))

(write (if (= failures 0) 'lists-good (list 'failures failures))) (newline)
(exit (if (= failures 0) 0 1))
