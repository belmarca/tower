;; (tower syntax), the part that is ours: phases, define-macro, local-expand, and errors. The rest is in
;; tower-syntax-case.scm.

(import (scheme base) (scheme case-lambda) (scheme write) (scheme eval) (scheme repl) (tower syntax) (libraries helpers) (check)
        (for-syntax (rename (libraries helpers) (next! next-1!)) (for-syntax (prefix (libraries helpers) two-))))

;; ---- What belongs to the transformer is not what belongs to the program (Guile takes the inner x here)
(define x 'global)
(define-syntax phases-apart (lambda (s) (let ((x 'transformer)) (syntax-case s () ((_) #'x)))))
(check (let ((x 'local)) (phases-apart)) => 'global)

;; ---- Code for the next phase, and its state
(define-for-syntax (twice x) (list x x))
(define-syntax dup (lambda (s) (syntax-case s () ((_ e) #`(list #,@(twice #'e))))))
(check (dup (+ 1 2)) => '(3 3))
(begin-for-syntax
  (define uses 0)
  (define (use!) (set! uses (+ uses 1)) uses))
(define-syntax use (lambda (s) (use!)))
(check (list (use) (use) (use)) => '(1 2 3))
(define uses 'at-run-time)               ; another variable
(check (list uses (use)) => '(at-run-time 4))
(check (let () (begin-for-syntax (define inside 6)) (define-syntax m (lambda (s) (* inside 7))) (m)) => 42)

;; ---- A library at three phases
(define-syntax next-at-1 (lambda (s) (next-1!)))
(check (list (next!) (next!) (next-at-1) (next-at-1) (next-at-1) (next!)) => '(1 2 1 2 3 3))
(define-syntax pair-of (lambda (s) (doubled s)))
(check (let ((n 0)) (pair-of (begin (set! n (+ n 1)) n))) => '(1 1))
(check (list (if-even 4 'even 'odd) (if-even 5 'even 'odd)) => '(even odd))
;; A transformer in a transformer in a transformer
(define-syntax at-three
  (lambda (s)
    (define-syntax at-two
      (lambda (s)
        (define-syntax at-one (lambda (s) #'(two-next!)))
        (let ((n (at-one))) (if (= n 1) #'(list 'two (next-1!)) #'(list n)))))
    (datum->syntax s (list 'quote (at-two)))))
(check (at-three) => '(two 4))

;; ---- Macros without hygiene
(define-macro (inc! x . n) `(set! ,x (+ ,x ,(if (pair? n) (car n) 1))))
(check (let ((a 1)) (inc! a) (inc! a 5) a) => 7)
(define-macro my-list (lambda l (cons 'list (reverse l))))
(check (my-list 1 2 3) => '(3 2 1))
(define-macro (anaphoric-if c a b) `(let ((it ,c)) (if it ,a ,b)))
(check (anaphoric-if (assv 1 '((1 . one))) (cdr it) 'none) => 'one)
(define-macro (careful-or a b) (let ((t (gensym))) `(let ((,t ,a)) (if ,t ,t ,b))))
(check (let ((t 5)) (careful-or #f t)) => 5)
(check (let () (define-macro (def n v) `(define ,n ,v)) (def z 8) z) => 8)

;; ---- local-expand, and values for other macros
(define-syntax one-plus (syntax-rules () ((_ e) (+ 1 e))))
(define-syntax head-of (lambda (s) (syntax-case s () ((_ e) (syntax-case (local-expand #'e) () ((h . r) #''h))))))
(define-syntax head-stopped (lambda (s) (syntax-case s () ((_ e) (syntax-case (local-expand #'e #'one-plus) () ((h . r) #''h))))))
(check (list (head-of (one-plus 2)) (head-stopped (one-plus 2)) (head-of (car 2))) => '(+ one-plus car))
(define-syntax add-one-to-operand
  (lambda (s) (syntax-case s () ((_ e) (syntax-case (local-expand #'e) () ((f a b) #'(let ((x 100)) (f a (+ x b)))))))))
(check (let ((x 1)) (add-one-to-operand (one-plus x))) => 102)
(define-syntax color (list 'red 'green))
(define-syntax colors (lambda (s) (syntax-case s () ((_ n) (datum->syntax s (list 'quote (syntax-local-value #'n)))))))
(check (colors color) => '(red green))
(define-syntax line-of (lambda (s) (cdr (syntax-source s))))
(check (- (line-of) (line-of)) => 0)
(check (- (line-of)
          (line-of)) => -1)

;; ---- case-lambda: clauses that are syntax objects, and in a transformer
(define-syntax with-clause
  (lambda (s)
    (syntax-case s ()
      ((_ c) (with-syntax (((formals . body) #'c)) #`(case-lambda #,#'c (formals . body) ((a b . rest) (list a b rest))))))))
(check (let* ((rest 'mine) (f (with-clause ((a) (list a rest))))) (list (f 1) (f 1 2 3))) => '((1 mine) (1 2 (3))))
(define-for-syntax sum (case-lambda (() #'0) ((e) e) ((e . more) #`(+ #,e #,(apply sum more)))))
(define-syntax sum-of (lambda (s) (syntax-case s () ((_ e ...) (apply sum #'(e ...))))))
(check (let ((+ -)) (list (sum-of) (sum-of 1) (sum-of 1 2 3))) => '(0 1 6))
(define-syntax arity
  (lambda (s) ((case-lambda ((s) (syntax-case s () ((_ e ...) (length #'(e ...))))) ((s . more) 'more)) s)))
(check (arity a b c) => 3)

;; ---- Syntax objects that outlive the expansion they come from
(begin-for-syntax (define kept #f))
(define-syntax keep! (lambda (s) (syntax-case s () ((_ e) (begin (set! kept #'e) #''kept)))))
(define-syntax kept-one (lambda (s) kept))
(define y 'outer)
(check (let ((y 'inner)) (list (keep! y) (kept-one) (let ((y 'innermost)) (kept-one)))) => '(kept inner inner))
(check (begin (keep! (list y x)) (let ((y 1) (x 2)) (kept-one))) => '(outer global))
(define-syntax wrapped (lambda (s) #`(let ((x 0)) (list x #,(datum->syntax s (list #'list kept 'x))))))
;; It is no operand of this expansion, so it counts as inserted by it: like the x of the template.
(check (let ((x 3)) (wrapped)) => '(0 ((outer 0) 3)))

;; ---- Errors
(define (message form)                   ; forms with definitions: `environment' would give an immutable place
  (guard (e ((error-object? e) (error-object-message e)))
    (eval form (interaction-environment))))
(define (has? part s)
  (let ((n (string-length part)))
    (let loop ((i 0)) (cond ((> (+ i n) (string-length s)) #f) ((string=? part (substring s i (+ i n))) #t) (else (loop (+ i 1)))))))
(define-syntax check-message
  (syntax-rules () ((_ part form) (check (let ((m (message 'form))) (or (and (string? m) (has? part m)) m)) => #t))))

;; After both definitions, x in the template of g could be either: neither set of scopes contains the other
(check-message "ambiguous: "
  (begin
    (define-for-syntax plain #'x)
    (define-syntax f
      (lambda (s) (syntax-case s () ((_ g) #'(begin (define x 1) (define-syntax g (lambda (s) #`(begin (define #,plain 2) x))))))))
    (f g)
    (g)))
(check-message "exists only at run time, use define-for-syntax" (begin (define helper 1) (define-syntax m (lambda (s) helper)) (m)))
(check-message "exists at another phase" (let ((v 1)) (define-syntax m (lambda (s) v)) (m)))
(check-message "a symbol without scopes" (begin (define-syntax m (lambda (s) 'car)) (m)))
(check-message "outside of its scope" (begin (begin-for-syntax (define k #f)) (define-syntax k! (lambda (s) (syntax-case s () ((_ a) (begin (set! k #'a) 1))))) (define-syntax k? (lambda (s) k)) (list (let ((a 1)) (k! a)) (k?))))
(check-message "no clause matches" (begin (define-syntax m (lambda (s) (syntax-case s () ((_ a) #'a)))) (m)))
(check-message "a value, not a macro" (begin (define-syntax m 5) (m)))
(check-message "too odd" (begin (define-syntax m (lambda (s) (syntax-violation 'm "too odd" s))) (m 1)))
(check (eval '(let () (define-syntax m (lambda (s) (syntax-case s () ((_ a) #'(list a 'a))))) (m (+ 1 2))) (environment '(scheme base) '(tower syntax)))
       => '(3 (+ 1 2)))

(finish)
