;; Local procedures that look at the number of their arguments, and have variables of their own (src/clauses.scm): each kind, called with 0 to 9
;; arguments in every way: known, unknown, in tail position, by apply; right and wrong numbers. What is wanted is said by a list of patterns that
;; an interpreter below goes through, which shares nothing with the compiler. Prints nothing but the last line if good.

(define turns (let ((args (command-line))) (if (null? args) 100000 (string->number (car args)))))
(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1)) (write (list name 'got got 'wanted wanted)) (newline))))
(define (message thunk) (try thunk condition->string))
(define hidden (make-vector 4 #f))       ; what comes from here, the compiler does not know
(define (hide x) (vector-set! hidden 0 x) (make-vector 50 x) (vector-ref hidden 0))
(define (upto n) (map (lambda (i) (+ i 1)) (iota n)))

;; ((required rest?) ...) -> what the arguments 1 2 ... n give: (number of the clause, x, the arguments, the rest as a list)
(define (wanted patterns n)
  (let loop ((l patterns) (i 0))
    (cond ((null? l) 'wrong)
          ((if (cadr (car l)) (>= n (car (car l))) (= n (car (car l))))
           (append (list i 'x) (list-head (upto n) (car (car l))) (if (cadr (car l)) (list (list-tail (upto n) (car (car l)))) '())))
          (else (loop (cdr l) (+ i 1))))))
(define (result f)
  (let ((r (message f)))
    (if (and (string? r) (string-prefix? "wrong number of arguments: " r)) 'wrong r)))

;; Each kind: a procedure as a value, and the same where the compiler sees all calls and no closure is needed.
(define-macro (kind name patterns procedure)
  (let ((calls (lambda (f) (map (lambda (n) `((,n) (,f ,@(map (lambda (i) (+ i 1)) (iota n))))) (iota 10)))))
    `(let ()
       (define (make x) ,procedure)
       (define f (hide (make (hide 'x))))
       (define (known n x) (let ((f ,procedure)) (car (list (case n ,@(calls 'f) (else #f))))))
       (define (known-tail n x) (let ((f ,procedure)) (case n ,@(calls 'f) (else #f))))
       (define (both n x) (let ((f ,procedure)) (vector-set! hidden 1 f) (case n ,@(calls 'f) (else #f))))      ; known, but there is a closure
       (define (unknown f n) (car (list (case n ,@(calls 'f) (else #f)))))
       (define (unknown-tail f n) (case n ,@(calls 'f) (else #f)))
       (for-each
         (lambda (n)
           (let ((w (wanted ',patterns n)))
             (check (list ,name n 'known) (result (lambda () (known n (hide 'x)))) w)
             (check (list ,name n 'known-tail) (result (lambda () (known-tail n (hide 'x)))) w)
             (check (list ,name n 'both) (result (lambda () (both n (hide 'x)))) w)
             (check (list ,name n 'of-both) (result (lambda () (unknown (vector-ref hidden 1) n))) w)
             (check (list ,name n 'unknown) (result (lambda () (unknown f n))) w)
             (check (list ,name n 'unknown-tail) (result (lambda () (unknown-tail f n))) w)
             (check (list ,name n 'apply) (result (lambda () (apply f (upto n)))) w)))
         (iota 10)))))

(kind 'proper ((0 #f) (1 #f) (2 #f)) (case-lambda (() (list 0 x)) ((a) (list 1 x a)) ((a b) (list 2 x a b))))
(kind 'one ((1 #f)) (case-lambda ((a) (list 0 x a))))
(kind 'hole ((3 #f) (1 #f) (5 #f)) (case-lambda ((a b c) (list 0 x a b c)) ((a) (list 1 x a)) ((a b c d e) (list 2 x a b c d e))))
(kind 'rest ((0 #f) (2 #f) (3 #t)) (case-lambda (() (list 0 x)) ((a b) (list 1 x a b)) ((a b c . r) (list 2 x a b c r))))
(kind 'all ((1 #f) (0 #t)) (case-lambda ((a) (list 0 x a)) (r (list 1 x r))))
(kind 'shadowed ((1 #f) (1 #t) (2 #f) (0 #f)) (case-lambda ((a) (list 0 x a)) ((a . r) (list 1 x a r)) ((a b) (list 2 x a b)) (() (list 3 x))))
(kind 'rest-first ((2 #t) (2 #f) (1 #f)) (case-lambda ((a b . r) (list 0 x a b r)) ((a b) 'never) ((a) (list 2 x a))))
(kind 'many ((1 #f) (6 #f) (7 #f) (9 #f))
  (case-lambda ((a) (list 0 x a)) ((a b c d e f) (list 1 x a b c d e f)) ((a b c d e f g) (list 2 x a b c d e f g)) ((a b c d e f g h i) (list 3 x a b c d e f g h i))))
(kind 'many-only ((7 #f) (8 #t)) (case-lambda ((a b c d e f g) (list 0 x a b c d e f g)) ((a b c d e f g h . r) (list 1 x a b c d e f g h r))))
;; The same by hand
(kind 'optional ((1 #f) (2 #t)) (lambda (a . more) (if (null? more) (list 0 x a) (list 1 x a (car more) (cdr more)))))
(kind 'list ((0 #t)) (lambda l (list 0 x l)))
(kind 'changed ((1 #f) (1 #t)) (lambda (a . more) (if (pair? more) (begin (set! more (cons 0 more)) (list 1 x a (cdr more))) (list 0 x a))))
(kind 'by-variable ((2 #f) (3 #f) (1 #t))
  (lambda (a . more)
    (let ((b (if (pair? more) more '())))
      (if (null? b) (list 2 x a b)
          (let ((c (cdr b))) (if (null? c) (list 0 x a (car b)) (if (null? (cdr c)) (list 1 x a (car b) (car c)) (list 2 x a b))))))))

;; ---- Variables ----------------------------------------------------------------------------------------
;; Each clause needs others; some are assigned, some are made later than the closure.
(define (several a b c d)
  (define n 0)
  (define f
    (case-lambda
      (() (set! n (+ n 1)) (list n a))
      ((x) (list b x (g x)))
      ((x y) (set! c (cons x c)) (list c d (f)))
      ((x y . more) (list d a more (if (null? (cdr more)) f 'more)))))
  (define g (case-lambda ((x) (list 'g x d (procedure? f))) ((x y) (f x y))))
  (list f g))
(let* ((l (several (hide 1) (hide 2) (hide '()) (hide 4))) (f (hide (car l))) (g (hide (cadr l))))
  (check 'several (list (f)) '((1 1)))
  (check 'several-1 (f 7) '(2 7 (g 7 4 #t)))
  (check 'several-2 (list (f 'x 'y) (g 'z 'y)) '(((x) 4 (2 1)) ((z x) 4 (3 1))))
  (check 'several-rest (let ((r (f 1 2 3))) (list (car r) (caddr r) (eq? (cadddr r) f))) '(4 (3) #t))
  (check 'several-more (f 1 2 3 4) '(4 1 (3 4) more))
  (check 'several-wrong (map (lambda (t) (result t)) (list (lambda () (g)) (lambda () (g 1 2 3)))) '(wrong wrong)))
;; Clauses that call each other, as loops and not, as a value and not.
(define-macro (counting name wrap)
  `(define (,name n step)
     (define count
       (case-lambda (() (count n))
                    ((i) (count i '()))
                    ((i l) (if (<= i 0) (length l) (count (- i step) (cons (if (= i 1) (count 0 '(1 2)) i) l))))))
     (,wrap count)
     (+ (count) (count 10) (count 10 '(1)))))
(counting count-known list)
(counting count-hidden hide)
(check 'count-known (count-known turns 1) (+ turns 21))
(check 'count-hidden (count-hidden turns 1) (+ turns 21))
(define (deep x)
  (define f (case-lambda ((n) (if (= n 0) '() (cons x (f (- n 1) x)))) ((n y) (if (= n 0) (list y) (+ 0 (length (cons y (f (- n 1)))))))))
  f)
(check 'deep (result (lambda () ((hide (deep 1)) 0 5))) '(5))
(define (depth x) (define f (case-lambda ((n) (if (= n 0) 0 (+ x (f (- n 1) x)))) ((n y) (if (= n 0) 0 (+ y (f (- n 1))))))) f)
(check 'depth ((hide (depth 1)) (* 10 turns)) (* 10 turns))
;; Procedures made in a clause keep what they have captured, among it what was in the list.
(define (inner x) (lambda (a . more) (if (null? more) (lambda () (list x a)) (let ((b (car more))) (lambda () (set! b (+ b 1)) (list x a b))))))
(let ((f (hide (inner 0))))
  (let ((p (f 1)) (q (f 1 2)) (r (f 1 5)))
    (check 'inner (let* ((a (p)) (b (q)) (c (q)) (d (r))) (list a b c d)) '((0 1) (0 1 3) (0 1 4) (0 1 6)))))

;; Many variables: clauses that only need some of them, with calls in between, so that frames may keep the closure; and as procedures that are only
;; called, in loops, where they become closures of their own.
(define (many a b c d e g)
  (define f
    (case-lambda
      ((x) (let ((y ((vector-ref hidden 3) x))) (let ((z ((vector-ref hidden 3) y))) (list a b y z))))
      ((x y) (let ((z ((vector-ref hidden 3) x))) (list a b c d e g z ((vector-ref hidden 3) y) (f z) a g)))
      ((x y . more) (let loop ((l more) (s 0)) (if (pair? l) (loop (cdr l) (+ s ((vector-ref hidden 3) (car l)) c d)) (list s e g))))))
  f)
(define (many-called a b c d e g n)
  (define f
    (case-lambda
      ((x) (let ((y ((vector-ref hidden 3) x))) (if (> x 0) (+ a b (f (- x 1) y)) (+ a b c d e g))))
      ((x y) (let ((z ((vector-ref hidden 3) y))) (if (> x 0) (+ c d (f (- x 1))) (- z y a b c d e g))))))
  (let loop ((i 0) (s 0)) (if (< i n) (loop (+ i 1) (+ s (f 5) (f 4 i))) s)))
(vector-set! hidden 3 (lambda (x) (make-vector 20 x) (+ x 1)))
(let ((f (hide (many 1 2 3 4 5 6))))
  (check 'many-1 (f 10) '(1 2 11 12))
  (check 'many-2 (f 10 20) '(1 2 3 4 5 6 11 21 (1 2 12 13) 1 6))
  (check 'many-rest (f 1 2 3 4 5) '(36 5 6)))
(check 'many-called (many-called 1 2 3 4 5 6 1000) (let ((five (+ 3 7 3 7 3 (- 1 21))) (four (+ 7 3 7 3 (- 1 21)))) (* 1000 (+ five four))))

;; It is mentioned, but nobody can call it: the program must be linked nevertheless.
(define (never-called b) (let ((f (lambda l (cons b '())))) (if (procedure? f) 'made (map f (list b)))))
(define (mentioned) (let ((f (lambda l '(1)))) (if (eq? f (vector-ref hidden 3)) (if (pair? f) (f 1 2) (f)) 'other)))
(check 'mentioned (list (never-called 1) (mentioned)) '(made other))

;; ---- What once kept the compiler busy ----------------------------------------------------------------
;; A continuation that must be kept, in a body that is copied: the procedure is analyzed twice, and must get the same clauses.
(define (keeps x)
  ((hide (lambda (a . more) (+ (if (pair? more) (car more) a) (call/cc (lambda (k) (vector-set! hidden 1 (lambda (v) (k v))) x))))) 5))
(check 'keeps (keeps 3) 8)
;; Two with the same variable as their body, but other parameters.
(define (same-body x) (list ((hide (lambda l x)) 1 2) ((hide (lambda (a b . l) x)) 1 2) (message (lambda () (string? ((hide (lambda (a b . l) x)) 1))))))
(check 'same-body (list-head (same-body 7) 2) '(7 7))
(check 'same-body-wrong (string? (caddr (same-body 7))) #t)
;; Each in the code that follows the test of the one around it: 12 of them, so that copies of copies would be noticed.
(define-macro (nest x . l)
  (if (null? l) x `((hide (lambda (a . l) (+ (if (pair? l) (car l) a) (nest ,x ,@(cdr l))))) ,(car l))))
(check 'nest (nest 1 1 2 3 4 5 6 7 8 9 10 11 12) 79)

;; ---- Parameters: how the library uses them -----------------------------------------------------------
(define p (make-parameter 1))
(define q (make-parameter '(2) (lambda (x) (cons 'q x))))
(define (both) (list (p) (q)))
(check 'parameters (list (both) (parameterize ((p 5) (q '(6))) (list (both) (parameterize ((p 7)) (both)) (both))) (both))
       '((1 (q 2)) ((5 (q 6)) (7 (q 6)) (5 (q 6))) (1 (q 2))))
(check 'parameter-hidden ((hide p)) 1)

;; ---- Collections, interrupts and other threads while a clause waits or loops -----------------------
(define (busy id)
  (define f
    (case-lambda ((n) (if (= n 0) (list id) (f n (make-vector 3 id))))
                 ((n v) (let ((r (f (- n 1)))) (if (and (eq? (vector-ref v 2) id) (eq? (car r) id)) r 'broken)))))
  (vector-set! hidden 2 f)
  (let loop ((i 0) (l '()))
    (if (= i 20) (reverse l) (loop (+ i 1) (cons (f (quotient turns 100)) l)))))
(let ((threads (map (lambda (i) (spawn (lambda () (busy (list i))))) (iota 8))))
  (check 'threads (map thread-join threads) (map (lambda (i) (map (lambda (j) (list (list i))) (iota 20))) (iota 8))))
(define (allocating x) (case-lambda (() (cons x x)) ((a) (list a x a x)) ((a . more) (cons x more))))
(let ((f (hide (allocating '(0)))))
  (let loop ((i 0) (l '()))
    (if (< i turns) (loop (+ i 1) (let ((r (list (f) (f i) (f i i i)))) (if (= (remainder i 100) 0) (cons r l) l)))
        (check 'allocating (let all ((l l) (i (* 100 (quotient (- turns 1) 100))))
                             (if (null? l) #t (if (equal? (car l) (list '((0) 0) (list i '(0) i '(0)) (list '(0) i i))) (all (cdr l) (- i 100)) (car l))))
               #t))))

;; A clause that returns such a procedure: what this does with a wrong number of arguments says nothing about the clause.
(define (nested k)
  (define f (case-lambda ((a) k) ((a b) (case-lambda ((x) (list a b x k)) ((x y) (list a b x y))))))
  (list (hide f) (f 1) ((f 1 2) 3) ((f 1 2) 3 4)))
(let* ((l (nested 'k)) (f (car l)))
  (check 'nested-known (cdr l) '(k (1 2 3 k) (1 2 3 4)))
  (check 'nested-unknown (list (f 1) ((f 1 2) 3) ((f 1 2) 3 4)) '(k (1 2 3 k) (1 2 3 4)))
  (check 'nested-wrong (list (result (lambda () (f 1 2 3))) (result (lambda () ((f 1 2) 1 2 3)))) '(wrong wrong)))

(display (if (= failures 0) "clauses: all good\n" "clauses: FAILED\n"))
(if (> failures 0) (exit 1))
