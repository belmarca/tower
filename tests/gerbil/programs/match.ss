;;; match.ss -- pattern matching: derivatives simplified, and an interpreter for a small language.
(export main)
(def (d e x)
  (match e
    ((? number?) 0)
    ((? symbol?) (if (eq? e x) 1 0))
    (['+ a b] ['+ (d a x) (d b x)])
    (['* a b] ['+ ['* a (d b x)] ['* (d a x) b]])
    (['expt a n] ['* ['* n ['expt a (- n 1)]] (d a x)])))
(def (simplify e)
  (match e
    ([op a b]
     (match [op (simplify a) (simplify b)]
       (['+ 0 b] b) (['+ a 0] a) (['* 0 _] 0) (['* _ 0] 0) (['* 1 b] b) (['* a 1] a) (['expt a 1] a)
       (['+ (? number? a) (? number? b)] (+ a b)) (['* (? number? a) (? number? b)] (* a b))
       (['* (? number? a) ['* (? number? b) c]] ['* (* a b) c])
       (e e)))
    (e e)))
(def (size e) (if (pair? e) (foldl (lambda (x s) (+ s (size x))) 0 e) 1))
(def (run e env)
  (match e
    ((? number?) e)
    ((? symbol?) (cdr (assq e env)))
    (['if a b c] (if (run a env) (run b env) (run c env)))
    (['let x a b] (run b (cons (cons x (run a env)) env)))
    (['fn x b] (lambda (v) (run b (cons (cons x v) env))))
    (['rec f x b] (let (cell (cons f #f)) (let (g (lambda (v) (run b (cons (cons x v) (cons cell env))))) (set! (cdr cell) g) g)))
    ([(? (cut memq <> '(+ - <)) op) a b]
     (let ((a (run a env)) (b (run b env))) (case op ((+) (+ a b)) ((-) (- a b)) (else (< a b)))))
    ([f a] ((run f env) (run a env)))))
(def fib '((rec fib n (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2))))) 22))
(def expression '(* (+ (expt x 3) (* 2 (expt x 2))) (+ (* x (expt y 4)) (+ (* 5 x) (expt (+ x 1) 6)))))
(def (main (n "1"))
  (let (n (string->number n))
    (let lp ((i 0) (s 0))
      (if (< i (* n 4000))
        (lp (1+ i) (+ s (size (simplify (d (simplify (d (simplify (d expression 'x)) 'x)) 'x)))))
        (begin (display s) (newline))))
    (let lp ((i 0) (s 0)) (if (< i (* n 10)) (lp (1+ i) (+ s (run fib []))) (begin (display s) (newline))))))
