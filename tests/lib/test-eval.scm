(include "check.scm")
(include "../../lib/eval.scm")
(export-library)                        ; programs find procedures by name

;; A small translator from source to core. Each program is run by eval-core, and
;; directly by the system the tests run on: results must agree.
(define-record variable name)

(define core-primitives
  '(cons car cdr set-car! set-cdr! eq? pair? null? fixnum? flonum? char? symbol? string? vector? procedure? record?
    + - * / = < > <= >= quotient remainder bitwise-and bitwise-or bitwise-xor shift-left shift-right wrap+ wrap- wrap*
    fixnum->flonum flonum->fixnum flsqrt flfloor flonum-high flonum-low make-flonum char->integer integer->char
    string-length string=? string-hash byte-ref byte-set! vector-length vector-ref vector-set! vector symbol-value set-symbol-value!
    symbol-bound? symbol-name symbol-hash %record %record? %record-ref %record-set! void eof-object))

(define (core x env)
  (define (all l) (map (lambda (x) (core x env)) l))
  (define (bind names) (append (map (lambda (n) (cons n (make-variable n))) names) env))
  (define (vars names env) (map (lambda (n) (cdr (assq n env))) names))
  (match x
    ((? symbol? x) (let ((v (assq x env))) (if v (cdr v) (list 'global x))))
    ((? pair? (op . args))
     (if (assq op env)
         (cons 'call (all x))
         (match x
           (('quote d) x)
           (('if a b c) (cons 'if (all (cdr x))))
           (('begin . l) (cons 'begin (all l)))
           (('set! v e)
            (let ((place (assq v env)))
              (if place (list 'set-local! (cdr place) (core e env)) (list 'set-global! v (core e env)))))
           (('let bindings body)
            (let ((env2 (bind (map car bindings))))
              (list 'let (map list (vars (map car bindings) env2) (all (map cadr bindings))) (core body env2))))
           (('letrec bindings body)
            (let ((env2 (bind (map car bindings))))
              (list 'letrec
                    (map (lambda (v b) (list v (core (cadr b) env2))) (vars (map car bindings) env2) bindings)
                    (core body env2))))
           (('lambda params body)
            (let ((names (let flat ((p params)) (cond ((null? p) '()) ((pair? p) (cons (car p) (flat (cdr p)))) (else (list p))))))
              (let ((env2 (bind names)))
                (list 'lambda #f (vars names env2) (not (list? params)) (core body env2) x))))
           (else (if (memq op core-primitives) (cons 'prim (cons op (all args))) (cons 'call (all x)))))))
    (_ (list 'quote x))))

(define (run x) (eval-core (core x '())))

;; The message of a condition, with every #<procedure ...> as #<procedure>: the
;; compiler and the evaluator know different things about them.
(define (message-of c)
  (let loop ((l (string->list (condition->string c))) (inside? #f) (acc '()))
    (cond ((null? l) (list->string (reverse acc)))
          ((string-prefix? "#<procedure" (list->string l)) (loop (list-tail l 11) #t (append (reverse (string->list "#<procedure")) acc)))
          ((and inside? (not (char=? (car l) #\>))) (loop (cdr l) #t acc))
          (else (loop (cdr l) #f (cons (car l) acc))))))

(define-macro (agree . programs)
  `(begin ,@(map (lambda (e)
                   `(check-value ',e
                                 (try (lambda () (run ',e)) message-of)
                                 (try (lambda () ,e) message-of)))
                 programs)))

(define global-variable 10)
(set-symbol-value! 'global-list (lambda l l)) ; not define: a compiler could drop it

(agree
 5 'a '(1 2) "s"
 global-variable
 no-such-variable
 (if #f 1 2) (if '() 1 2)
 (let ((x 1)) x) (let () 5)
 (let ((x 1) (y 2) (z 3)) (vector x y z))
 (let ((x 1)) (let ((x 2) (y x)) (cons x y)))
 (let ((a 1)) (let ((b 2)) (let ((c 3)) (let ((d 4)) (let ((e 5)) (let ((f 6)) (vector a b c d e f)))))))
 (let ((x 1)) (begin (set! x (+ x 1)) (set! x (* x 10)) x))
 (let ((x 1) (y 2)) (let ((z 3)) (begin (set! y 20) (set! x 10) (vector x y z))))
 (begin (set! global-variable (+ global-variable 1)) (set! global-variable (- global-variable 1)) global-variable)
 ;; every arity, called with every number of arguments
 ((lambda () 1)) ((lambda () 1) 2)
 ((lambda (a) a) 1) ((lambda (a) a)) ((lambda (a) a) 1 2)
 ((lambda (a b) (cons a b)) 1 2) ((lambda (a b) (cons a b)) 1)
 ((lambda (a b c) (vector a b c)) 1 2 3) ((lambda (a b c) a) 1 2 3 4)
 ((lambda (a b c d) (vector a b c d)) 1 2 3 4)
 ((lambda (a b c d e) (vector a b c d e)) 1 2 3 4 5) ((lambda (a b c d e) a) 1 2 3 4) ((lambda (a b c d e) a) 1 2 3 4 5 6)
 ((lambda l l)) ((lambda l l) 1 2 3)
 ((lambda (a . l) (cons l a)) 1) ((lambda (a . l) (cons l a)) 1 2 3) ((lambda (a . l) l))
 ((lambda (a b c d . l) (vector a b c d l)) 1 2 3 4) ((lambda (a b c d . l) (vector a b c d l)) 1 2 3 4 5 6 7)
 ;; closures
 (let ((make-adder (lambda (n) (lambda (x) (+ x n))))) (let ((f (make-adder 1)) (g (make-adder 10))) (cons (f 1) (g 1))))
 (let ((counter (let ((n 0)) (lambda () (begin (set! n (+ n 1)) n))))) (begin (counter) (counter) (counter)))
 ;; recursion and loops
 (letrec ((fact (lambda (n) (if (= n 0) 1 (* n (fact (- n 1))))))) (fact 15))
 (letrec ((even? (lambda (n) (if (= n 0) #t (odd? (- n 1))))) (odd? (lambda (n) (if (= n 0) #f (even? (- n 1)))))) (even? 1001))
 (letrec ((a 1) (b (+ a 1)) (c (* b 10))) (vector a b c))
 (letrec ((loop (lambda (i acc) (if (= i 0) acc (loop (- i 1) (+ acc i)))))) (loop 100000 0))
 (letrec ((down (lambda (i) (if (= i 0) 0 (+ 1 (down (- i 1))))))) (down 50000))
 ;; calls of library procedures and back
 (map (lambda (x) (* x x)) '(1 2 3))
 (global-list 1 2 3 4 5 6 7)
 (sort '(3 1 2) (lambda (a b) (< a b)))
 (apply (lambda (a b) (- a b)) '(5 3))
 ;; errors
 (car 5) (+ 1 'a) (5 6) (vector-ref (vector 1) 1) (error "msg" 1 2)
 (try (lambda () (car 5)) (lambda (c) (condition-kind c)))
 (+ 1 (with-handler (lambda (c) 41) (lambda () (car 5))))
 ;; continuations; the second shows that bindings are not reused when a scope is entered again
 (+ 1 (call/cc (lambda (k) (+ 10 (k 1)))))
 (let ((again #f) (saved '()) (n 0))
   (let ((x (call/cc (lambda (k) (begin (set! again k) 0)))))
     (begin
       (set! saved (cons (lambda () x) saved))
       (set! n (+ n 1))
       (if (< n 3) (again n) (map (lambda (f) (f)) saved)))))
 ;; each primitive once
 (vector (cons 1 2) (car '(1)) (cdr '(1)) (eq? 1 1) (pair? 1) (null? '()) (fixnum? 1) (flonum? 1) (char? #\a) (symbol? 'a)
         (string? "a") (vector? '#(1)) (procedure? car) (record? 1))
 (let ((p (cons 1 2))) (begin (set-car! p 3) (set-cdr! p 4) p))
 (vector (+ 1 2) (- 1 2) (* 3 2) (/ 3 2) (= 1 2) (< 1 2) (> 1 2) (<= 1 2) (>= 1 2) (quotient 7 2) (remainder 7 2)
         (bitwise-and 6 3) (bitwise-or 6 3) (bitwise-xor 6 3) (shift-left 1 4) (shift-right -16 2) (wrap+ 1 2) (wrap- 1 2)
         (wrap* 4294967297 4294967297))
 (vector (fixnum->flonum 1) (flonum->fixnum 1.7) (flsqrt 4.) (flfloor 1.5) (flonum-high 1.5) (flonum-low .1) (make-flonum 1073741824 0)
         (char->integer #\a) (integer->char 97))
 (let ((s (make-string 3 97)) (v (vector 1 2))) (begin (byte-set! s 1 98) (vector-set! v 0 s) (vector s v (byte-ref s 1) (string-length s) (vector-length v) (vector-ref v 1))))
 (vector (symbol-value 'global-variable) (symbol-bound? 'car-car) (symbol-name 'abc) (symbol-hash 'abc))
 (begin (set-symbol-value! 'fresh-variable 5) (symbol-value 'fresh-variable))
 (let ((r (%record 'type 1 2))) (begin (%record-set! r 1 5) (vector (%record? r 'type) (%record? r 'other) (%record-ref r 1) (record? r))))
 (vector (string=? "ab" (string-append "a" "b")) (string=? "ab" "ac") (string-hash "ab"))
 (vector) (void) (eof-object))

;; All operations of the compiler that programs can write must be known to the evaluator.
(include "../../src/prims.scm")
(check (filter (lambda (name)
                 (not (or (char=? (string-ref (symbol->string name) 0) #\%) (eq? name 'vector) (table-ref %primitives name #f))))
               (map car primitive-list))
       '())

(check (run '(letrec ((loop (lambda (i) (if (= i 0) 'done (loop (- i 1)))))) (loop 300000))) 'done)
(check-error (eval-core '(nonsense)) "eval-core: not a core expression: (nonsense)")
(check-error (eval-core '(prim nonsense)) "eval-core: unknown primitive: nonsense")
(check-error (eval-core (make-variable 'x)) "eval-core: variable out of scope: #<variable x>")

(finish)
