;; (tower syntax), the part that others have too: macros that are procedures. Guile 3 gives the same
;; answers, with (guile) in place of (tower syntax).

(import (scheme base) (scheme write) (tower syntax) (check))

;; ---- Patterns, fenders, templates
(define-syntax swap!
  (lambda (x)
    (syntax-case x ()
      ((_ a b) (and (identifier? #'a) (identifier? #'b)) #'(let ((tmp a)) (set! a b) (set! b tmp)))
      ((_ a b) #''not-variables))))
(check (let ((tmp 1) (other 2)) (swap! tmp other) (list tmp other)) => '(2 1))
(check (swap! 1 2) => 'not-variables)

(define-syntax kind
  (lambda (x)
    (syntax-case x (else)
      ((_ else) #''else) ((_ 5) #''five) ((_ "s") #''string) ((_ #(a b ...)) #''(vector a b ...))
      ((_ (a . b)) #''(pair a b)) ((_ ()) #''nil) ((_ a) (identifier? #'a) #''identifier) ((_ . _) #''other))))
(check (list (kind else) (kind 5) (kind "s") (kind #(1 2 3)) (kind (1 . 2)) (kind ()) (kind x) (kind 6) (kind 1 2))
       => '(else five string (vector 1 2 3) (pair 1 2) nil identifier other other))
(check (let ((else 1)) (kind else)) => 'identifier)

(define-syntax my-let*
  (lambda (x)
    (syntax-case x ()
      ((_ () e1 e2 ...) #'(let () e1 e2 ...))
      ((_ ((v e) more ...) e1 e2 ...) #'(let ((v e)) (my-let* (more ...) e1 e2 ...))))))
(check (my-let* ((a 1) (b (+ a 1)) (a (* b 10))) (list a b)) => '(20 2))

(define-syntax numbered
  (lambda (x)
    (syntax-case x ()
      ((_ e ...)
       (with-syntax (((i ...) (let loop ((l #'(e ...)) (n 0)) (syntax-case l () (() '()) ((_ . r) (cons n (loop #'r (+ n 1))))))))
         #'(list (cons i e) ...))))))
(check (numbered 'a 'b 'c) => '((0 . a) (1 . b) (2 . c)))

(define-syntax quasi
  (lambda (x)
    (syntax-case x ()
      ((_ a b ...) #`(list #,(+ 1 2) 'a #,@(map (lambda (e) #`(* 2 #,e)) #'(b ...)) '#(#,#'a))))))
(check (quasi x 1 2) => '(3 x 2 4 #(x)))
(define-syntax escaped (lambda (x) (syntax-case x () ((_ a) #''(a (... ...))))))
(check (escaped 1) => '(1 ...))

;; ---- Identifiers
(define-syntax same-free (lambda (x) (syntax-case x () ((_ a b) (if (free-identifier=? #'a #'b) #'#t #'#f)))))
(define-syntax same-bound (lambda (x) (syntax-case x () ((_ a b) (if (bound-identifier=? #'a #'b) #'#t #'#f)))))
(define mine 1) (define yours 2)
(define-syntax with-mine (syntax-rules () ((_ m a) (m a mine))))
(check (list (same-free mine mine) (same-free mine yours) (same-free nothing nothing)) => '(#t #f #t))
(check (list (with-mine same-free mine) (with-mine same-bound mine)) => '(#t #f))
(check (let ((mine 1)) (with-mine same-free mine)) => #f)
(check (let ((x 1)) (let ((y 1)) (list (same-bound x x) (same-bound x y)))) => '(#t #f))

(define-syntax rotate
  (lambda (x)
    (syntax-case x ()
      ((_ a b ...)
       (with-syntax (((t ...) (generate-temporaries #'(a b ...))) ((v ...) #'(a b ...)) ((c ...) #'(b ... a)))
         #'(let ((t c) ...) (set! v t) ...))))))
(check (let ((a 1) (b 2) (t 3)) (rotate a b t) (list a b t)) => '(2 3 1))

;; ---- Breaking hygiene on purpose
(define-syntax while
  (lambda (x)
    (syntax-case x ()
      ((k c body ...)
       (with-syntax ((break (datum->syntax #'k 'break)))
         #'(call-with-current-continuation (lambda (break) (let loop () (if c (begin body ... (loop)) 'done)))))))))
(check (let ((n 0)) (while #t (set! n (+ n 1)) (if (= n 10) (break n)))) => 10)
(check (let ((n 0)) (let ((loop 5)) (while (< n loop) (set! n (+ n 1))))) => 'done)
(check (let ((n 0)) (while (< n 3) (while #t (set! n (+ n 1)) (break 'inner))) n) => 3)
;; A macro that uses it does not see the name, as `while' stands in its template
(define-syntax forever (syntax-rules () ((_ e) (while #t e))))
(check (let ((break (lambda (x) 'mine)) (n 0)) (while (< n 2) (forever (begin (set! n (+ n 1)) (if (= n 2) (break 1)))))) => 1)

(define-syntax record
  (lambda (x)
    (define (name . parts)
      (string->symbol (apply string-append (map (lambda (p) (if (string? p) p (symbol->string (syntax->datum p)))) parts))))
    (syntax-case x ()
      ((_ r f ...)
       (with-syntax ((make (datum->syntax #'r (name "make-" #'r)))
                     ((get ...) (map (lambda (f) (datum->syntax #'r (name #'r "-" f))) #'(f ...)))
                     ((i ...) (let loop ((l #'(f ...)) (n 0)) (syntax-case l () (() '()) ((_ . m) (cons n (loop #'m (+ n 1))))))))
         #'(begin (define (make f ...) (vector f ...)) (define (get p) (vector-ref p i)) ...))))))
(record point x y)
(check (let ((p (make-point 3 4))) (list (point-x p) (point-y p))) => '(3 4))
(check (let () (record point z) (point-z (make-point 5))) => 5)

;; ---- Macros used as identifiers
(define cell (vector 1))
(define-syntax v
  (make-variable-transformer
    (lambda (x) (syntax-case x (set!) ((set! _ e) #'(vector-set! cell 0 e)) ((_ a ...) #'(list 'call a ...)) (_ (identifier? x) #'(vector-ref cell 0))))))
(set! v (+ v 41))
(check (list v (v 1 2) (let ((v 5)) (set! v 6) v) cell) => '(42 (call 1 2) 6 #(42)))

(define-syntax inner-x (lambda (s) (syntax-case s () ((_ x) (let ((y #'x)) #`(list x #,y))))))
(check (inner-x 7) => '(7 7))

;; ---- Definitions in bodies, made by procedures
(define-syntax define-two
  (lambda (s) (syntax-case s () ((_ a) #'(begin (define a 1) (define hidden 2) (define (a-and-hidden) (list a hidden)) (set! a (a-and-hidden)))))))
(check (let () (define-two hidden) hidden) => '(1 2))
(check (let ((hidden 0)) (define-two z) (list z hidden)) => '((1 2) 0))
(check (let () (define-syntax get (lambda (s) #'later)) (define (f) (get)) (define later 5) (f)) => 5)
(check (let ((later 1)) (define-syntax get (lambda (s) #'later)) (define (f) (get)) (define later 5) (f)) => 5)
(check (let ()
         (define-syntax define-getter
           (lambda (s) (syntax-case s () ((_ m a) #'(begin (define x 1) (define-syntax m (lambda (s) (syntax-case s () ((_ b) #'(list x a b))))))))))
         (define x 2)
         (define-getter get x)
         (let ((x 3)) (get x)))
       => '(1 2 3))
(check (let () (define-syntax m (lambda (s) (syntax-case s () ((_ id e) #'(let ((id 1)) (let ((x 2)) (+ e id))))))) (let ((x 10)) (m y (+ x y)))) => 12)

;; A name is the same in all templates of a transformer, whatever is bound around them there
(define-syntax thrice
  (lambda (s)
    (define (twice l) (append l l))
    (syntax-case s ()
      ((_ e) (let ((l (list #'n))) (with-syntax ((rest #'n)) (let ((k 1)) #`(let ((n e)) (list n rest #,@(twice l))))))))))
(check (thrice (+ 1 2)) => '(3 3 3 3))

(finish)
