;; Section 4.3: macros
(import (scheme base) (check))

;; 4.3.1 Binding constructs for syntactic keywords
(check (let-syntax ((given-that (syntax-rules () ((_ test stmt1 stmt2 ...) (if test (begin stmt1 stmt2 ...))))))
         (let ((if #t)) (given-that if (set! if 'now)) if))
       => 'now)
(check (let ((x 'outer))
         (let-syntax ((m (syntax-rules () ((m) x))))
           (let ((x 'inner)) (m))))
       => 'outer)
(check (letrec-syntax ((my-or (syntax-rules ()
                                ((my-or) #f)
                                ((my-or e) e)
                                ((my-or e1 e2 ...) (let ((temp e1)) (if temp temp (my-or e2 ...)))))))
         (let ((x #f) (y 7) (temp 8) (let odd?) (if even?))
           (my-or x (let temp) (if y) y)))
       => 7)
(check (let-syntax ((foo (syntax-rules () ((_ x) (list x x)))) (bar (syntax-rules () ((_) 1)))) (foo (bar))) => '(1 1))

;; 4.3.2 Pattern language
(define-syntax be-like-begin
  (syntax-rules () ((be-like-begin name) (define-syntax name (syntax-rules () ((name expr (... ...)) (begin expr (... ...))))))))
(be-like-begin sequence)
(check (sequence 1 2 3 4) => 4)
(check (let ((=> #f)) (cond (#t => 'ok))) => 'ok)

(define-syntax tail (syntax-rules () ((_ x ... y z) (list 'y 'z '(x ...)))))
(check (tail 1 2 3 4) => '(3 4 (1 2)))
(check (tail 3 4) => '(3 4 ()))
(define-syntax dotted (syntax-rules () ((_ x ... y . z) (list '(x ...) 'y 'z))))
(check (dotted 1 2 3 . 4) => '((1 2) 3 4))
(check (dotted 1 2 3) => '((1 2) 3 ()))
(define-syntax in-vector (syntax-rules () ((_ #(a b ...) ...) '((a ...) #((b ...) ...)))))
(check (in-vector #(1 2 3) #(4) #(5 6)) => '((1 4 5) #((2 3) () (6))))
(define-syntax nested (syntax-rules () ((_ ((a b ...) ...) ...) '((a ... ...) (b ... ... ...) (((a (b ...)) ...) ...)))))
(check (nested ((1 2 3) (4)) () ((5 6))) => '((1 4 5) (2 3 6) (((1 (2 3)) (4 ())) () ((5 (6))))))
(define-syntax distribute (syntax-rules () ((_ (x ...) y ...) '((x y ...) ...))))
(check (distribute (1 2) a b) => '((1 a b) (2 a b)))
(define-syntax literal (syntax-rules (in) ((_ x in y) (list 'in x y)) ((_ x y z) (list 'other x z))))
(check (literal 1 in 2) => '(in 1 2))
(check (let ((in 5)) (literal 1 in 2)) => '(other 1 2))
(define-syntax datum (syntax-rules () ((_ 1) 'one) ((_ "s") 'string) ((_ #\c) 'char) ((_ (#t . x)) 'true) ((_ x) 'other)))
(check (list (datum 1) (datum "s") (datum #\c) (datum (#t 2)) (datum 1.5)) => '(one string char true other))
(define-syntax underscore (syntax-rules () ((_ _ x _) 'x)))
(check (underscore 1 2 3) => 2)
(define-syntax custom (syntax-rules ::: () ((_ (a b :::) :::) '((b ::: a) ::: ...))))
(check (custom (1 2 3) (4)) => '((2 3 1) (4) ...))
(define-syntax ellipsis-literal (syntax-rules (...) ((_ x ...) '(x dots)) ((_ x y) '(x y))))
(check (list (ellipsis-literal 1 ...) (ellipsis-literal 1 2)) => '((1 dots) (1 2)))
(define-syntax escaped (syntax-rules () ((_ x ...) '((... (y ...)) x ... (... ...)))))
(check (escaped 1 2) => '((y ...) 1 2 ...))

;; Hygiene
(define-syntax my-if (syntax-rules () ((_ c a b) (cond (c a) (else b)))))
(check (let ((else #f)) (my-if #f 1 2)) => 2)
(define-syntax swap! (syntax-rules () ((_ a b) (let ((tmp a)) (set! a b) (set! b tmp)))))
(check (let ((tmp 1) (other 2)) (swap! tmp other) (list tmp other)) => '(2 1))
(define-syntax while
  (syntax-rules () ((_ test body ...) (let loop () (when test body ... (loop))))))
(check (let ((i 0) (loop '())) (while (< i 3) (set! loop (cons i loop)) (set! i (+ i 1))) loop) => '(2 1 0))
(define (helper x) (* x 10))
(define-syntax use-helper (syntax-rules () ((_ x) (helper x))))
(check (let ((helper list)) (use-helper 4)) => 40)
(define-syntax quoted-names (syntax-rules () ((_ x) (let ((y 1)) '(x y)))))
(check (quoted-names y) => '(y y))
;; A macro that defines something under a name of its own does not touch ours
(define counter 'mine)
(define-syntax define-getter
  (syntax-rules () ((_ name value) (begin (define counter value) (define (name) counter)))))
(define-getter get 'theirs)
(check (list counter (get)) => '(mine theirs))
(define-getter get2 'second)
(check (list (get) (get2)) => '(theirs second))
;; Macros that make macros with free names of both
(define-syntax make-adder
  (syntax-rules () ((_ name n) (define-syntax name (syntax-rules () ((_ x) (let ((y n)) (+ x y))))))))
(make-adder add5 5)
(check (let ((y 1)) (add5 y)) => 6)
;; Recursion with accumulated temporaries: each binding is distinct
(define-syntax my-let*-reverse
  (syntax-rules ()
    ((_ () ((t e) ...) body) (let ((t e) ...) body))
    ((_ (e1 e2 ...) (b ...) body) (my-let*-reverse (e2 ...) (b ... (temp e1)) body))))
(check (my-let*-reverse (1 2 3) () 'ok) => 'ok)
;; From the Petrofsky tests
(check (let ((x 1)) (let-syntax ((foo (syntax-rules () ((_ y) (let-syntax ((bar (syntax-rules () ((_) (let ((x 2)) y))))) (bar)))))) (foo x))) => 1)
(check (let ((a 1)) (letrec-syntax ((foo (syntax-rules () ((_ b) (bar a b)))) (bar (syntax-rules () ((_ c d) (cons c (let ((c 3)) (list d c 'c))))))) (let ((a 2)) (foo a)))) => '(1 2 3 a))
(check (let () (define-syntax foo (syntax-rules () ((_) (bar)))) (define-syntax bar (syntax-rules () ((_) 5))) (foo)) => 5)
(define-syntax local-define (syntax-rules () ((_ x e) (define x e))))
(check (let () (local-define a 1) (local-define b (+ a 1)) (list a b)) => '(1 2))
(check (let ((f (lambda () (define-values (x y) (values 1 2)) (+ x y)))) (f)) => 3)
;; Shadowing a macro
(check (let ((when list)) (when 1 2)) => '(1 2))
(check (let () (define (unless . l) l) (unless 1 2)) => '(1 2))
(define-syntax ten (syntax-rules () ((_) 10)))
(define-syntax define-ten (syntax-rules () ((_ x) (define x (ten)))))
(define-ten z)
(check z => 10)

;; 4.3.3 syntax-error is tested in 6.12, with eval
(finish)
