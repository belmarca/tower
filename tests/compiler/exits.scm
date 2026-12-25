;; Continuations that become jumps (analyze-exit in src/lower.scm), and those that look alike but must not.
;; Run by the seed and compiled, in tests/compiler/run.sh. For R7RS: tests/r7rs/6.10-control.scm.
(include "../../lib/all.scm")

(define failures 0)
(define (check name got expected)
  (when (not (equal? got expected))
    (set! failures (+ failures 1))
    (write (list name 'got got 'expected expected)) (newline)))
(define seen '())
(define (note x) (set! seen (cons x seen)) x)
(define (opaque x) (vector-ref (vector x) 0))

;; Out of loops, one or two, with a value or none
(define (index-of x l)
  (call/cc (lambda (return)
    (let loop ((l l) (i 0)) (if (pair? l) (begin (if (equal? (car l) x) (return i)) (loop (cdr l) (+ i 1)))))
    #f)))
(check 'index (map (lambda (x) (index-of x '(a b c))) '(a c d)) '(0 2 #f))
(define (first-pair p a b)
  (call/cc (lambda (return)
    (for-each (lambda (x) (for-each (lambda (y) (if (p x y) (return (cons x y)))) b)) a)
    'none)))
(check 'pairs (list (first-pair < '(5 6) '(1 2 6)) (first-pair > '(1) '(2))) '((5 . 6) none))

;; Skip the rest of this turn
(define (sum-positive l)
  (let loop ((l l) (n 0))
    (if (null? l) n
        (loop (cdr l) (+ n (call/cc (lambda (next) (if (< (car l) 0) (next 0)) (note (car l)) (car l))))))))
(check 'next (sum-positive '(1 -2 3)) 4)
(check 'next-seen seen '(3 1))

;; Not in tail position, in a test, as an argument, two at once, the outer from the inner
(define (places n)
  (call/cc (lambda (j)
    (list n (call/cc (lambda (k)
      (if (= n 0) (+ 1 (k 'zero)))
      (if (if (= n 1) (k 'one) #f) (note 'never))
      (vector n (if (= n 2) (j 'all) n) (if (= n 3) (j (k 'inner)) n))))))))
(check 'places (map places '(0 1 2 3 4)) '((0 zero) (1 one) all (3 inner) (4 #(4 4 4))))

;; The value is a call in tail position: constant space when compiled. The seed copies its stack at each call/cc, which
;; takes memory that grows with the square of the depth: so it gets no argument, and 1000 turns.
(define turns (let ((l (command-line))) (if (pair? l) (string->number (car l)) 1000)))
(define (down n) (call/cc (lambda (return) (if (= n 0) (return 'done)) (return (down (- n 1))))))
(check 'tail (down turns) 'done)

;; Local procedures that call it: one that is called from two places, one that is a value
(define (lifted x) (call/cc (lambda (k) (define (f y) (if (odd? y) (k (list 'odd y)) y)) (+ (f x) (f (quotient x 2))))))
(check 'lifted (map lifted '(1 2 4)) '((odd 1) (odd 1) 6))
(define (closed l) (call/cc (lambda (k) (map (opaque (lambda (x) (if (odd? x) (k x) x))) l))))
(check 'closed (list (closed '(2 4)) (closed '(2 5 7))) '((2 4) 5))
;; One that must be kept around one that need not, and the other way round
(define (mixed x) (call/cc (lambda (j) (list x (call/cc (lambda (k) (if (= x 0) (k 'k)) (if (= x 1) ((opaque j) 'j)) x))))))
(check 'mixed (map mixed '(0 1 2)) '((0 k) j (2 2)))
(define (mixed2 x) (call/cc (lambda (j) (list x (call/cc (lambda (k) (if (= x 0) (j 'j)) (if (= x 1) ((opaque k) 'k)) x))))))
(check 'mixed2 (map mixed2 '(0 1 2)) '(j (1 k) (2 2)))

;; Three, one inside of the other, of which only the middle one is kept: then all are analyzed again. Come back to it, and
;; leave each of them from the innermost place
(define (three x)
  (let* ((again #f) (n 0)
         (r (call/cc (lambda (a)
              (list 'a (call/cc (lambda (b)
                (set! again b)
                (list 'b (call/cc (lambda (c)
                  (if (= x 0) (a 'from-a)) (if (= x 1) (b 'from-b)) (if (= x 2) (c 'from-c))
                  'end))))))))))
    (set! n (+ n 1))
    (if (= n 1) (again (list r)) (list n r))))
(check 'three (map three '(0 1 2 3)) '((2 (a (from-a))) (2 (a ((a from-b)))) (2 (a ((a (b from-c))))) (2 (a ((a (b end)))))))

;; Kept, assigned, returned
(define (again)
  (let* ((n 0) (saved #f) (x (call/cc (lambda (k) (set! saved k) 0))))
    (set! n (+ n 1))
    (if (< x 3) (saved (+ x 1)) (list n x))))
(check 'again (again) '(4 3))
(check 'assigned (call/cc (lambda (k) (set! k (let ((old k)) (lambda (x) (old (list x))))) (k 1))) '(1))
(check 'returned ((call/cc (lambda (k) k)) (lambda (x) 5)) 5)

;; The dynamic state is that outside again, also if the body has changed it in the same procedure
(define p (make-parameter 'outside))
(define (from-inside x)
  (let ((r (call/cc (lambda (k) (parameterize ((p 'inside)) (if x (k (p))) (list (p) 'end))))))
    (list r (p))))
(check 'state (list (from-inside #t) (from-inside #f)) '((inside outside) ((inside end) outside)))
(define (from-handler x)
  (let ((r (call/cc (lambda (k) (try (lambda () (if x (k 1)) (error "e")) (lambda (c) 'caught))))))
    (list r (try (lambda () (error "f")) (lambda (c) 'outer)))))
(check 'handler (list (from-handler #t) (from-handler #f)) '((1 outer) (caught outer)))
(define (in-loop l)                      ; each turn sets it anew
  (let loop ((l l) (out '()))
    (if (null? l) (reverse out)
        (loop (cdr l) (cons (cons (p) (call/cc (lambda (k) (parameterize ((p (car l))) (if (symbol? (p)) (k (p))) 'number)))) out)))))
(check 'state-loop (in-loop '(a 1 b)) '((outside . a) (outside . number) (outside . b)))

;; Flonums, and a frame in between
(define (first-big l) (call/cc (lambda (k) (let loop ((l l) (s 0.)) (if (null? l) s (let ((x (* 1.5 (car l)))) (if (> x 10.) (k x)) (loop (cdr l) (+ s x))))))))
(check 'flonums (list (first-big '(1. 2.)) (first-big '(1. 8. 2.))) '(4.5 12.))
(define (nested-value x) (+ 1 (call/cc (lambda (k) (k (+ 1 (call/cc (lambda (j) (if x (j 10) (k 20))))))))))
(check 'nested-value (list (nested-value #t) (nested-value #f)) '(12 21))

;; Exits of several procedures, src/downward.scm: passed on, in closures, out of recursion, and through handlers
(define (find-in tree good? k) (if (pair? tree) (begin (find-in (car tree) good? k) (find-in (cdr tree) good? k)) (if (good? tree) (k tree) #f)))
(define (search tree good?) (call/cc (lambda (k) (find-in tree good? k) 'none)))
(check 'recursion (list (search '((1 a) (b 2)) symbol?) (search '(1 2) symbol?)) '(a none))
(define (each f l) (if (pair? l) (begin (f (car l)) (each f (cdr l))) #f))
(define (closure-exit l) (+ 1 (call/cc (lambda (k) (each (lambda (x) (each (lambda (y) (if (= y 3) (k y) #f)) x)) l) 0))))
(check 'closures (list (closure-exit '((1 2) (3 4))) (closure-exit '((1)))) '(4 1))
(define (down-to n k) (if (= n 0) (k 'bottom) (+ 1 (down-to (- n 1) k))))
(define (bottom n) (list n (call/cc (lambda (k) (down-to n k)))))
(check 'deep (map bottom (list 0 1 100 turns)) (map (lambda (n) (list n 'bottom)) (list 0 1 100 turns)))
(define (kept-by x) (let ((v (vector x))) (lambda () ((vector-ref v 0) 'late))))
(define (outlives) (let ((n 0) (f #f)) (let ((r (call/cc (lambda (k) (set! f (kept-by k)) 'first)))) (set! n (+ n 1)) (if (= n 1) (f) (list r n)))))
(check 'outlives (outlives) '(late 2))
;; k and the exit of `try' share a place, and the handler calls k; a loop through a handler
(define (shared x) (call/cc (lambda (k) (try (lambda () (if x (error "e") 'no)) (lambda (c) (+ 1 (k 'from-handler)))))))
(check 'shared (list (shared #t) (shared #f)) '(from-handler no))
(define (handler-loop n) (try (lambda () (if (= n 0) 'end (error "again"))) (lambda (c) (handler-loop (- n 1)))))
(check 'handler-loop (handler-loop turns) 'end)
(define (exit-loop n) (call/cc (lambda (k) (if (= n 0) (find-in 'x symbol? k) (exit-loop (- n 1))))))
(check 'exit-loop (exit-loop turns) 'x)
;; A continuation from inside comes back, and leaves by the exit again
(define (come-back)
  (let* ((again #f) (n 0)
         (r (call/cc (lambda (k) (each (lambda (x) (let ((y (call/cc (lambda (c) (set! again c) x)))) (if (> y 5) (k y) #f))) '(1 2 3)) 'all))))
    (set! n (+ n 1))
    (cond ((= n 1) (again 1)) ((= n 2) (again 7)) (else (list r n)))))
(check 'come-back (come-back) '(7 3))
(check 'clean-up (let* ((l '()) (r (call/cc (lambda (k) (with-cleanup (lambda () (find-in '(1 b) symbol? (lambda (x) (error "x")))) (lambda () (set! l (cons 'clean l)) (k 'left))))))) (list r l)) '(left (clean)))

;; The wrong number of arguments remains an error
(check 'arguments (try (lambda () (call/cc (lambda (k) (if (opaque #t) (k 1 2)) 3))) (lambda (c) 'error)) 'error)

(display (if (= failures 0) "exits: all good" "exits: FAILURES"))
(newline)
(exit (if (= failures 0) 0 1))
