(exact-numbers)
(use "big.scm")
(use "plain.scm")
(define (attempt f) (try f (lambda (c) (condition->string c))))

(print huge " " below " " third " " maximum " " table)
(print (= huge (expt 2 100)) " " (eqv? huge (expt 2 100)) " " (equal? table (list 1/2 (cons (expt 10 21) -7/3) (vector 2.5 (- (expt 10 20) 1)))))
(print (+ maximum 1) " " (- below) " " (+ third 2/3) " " (+ 1 (* huge third)))      ; constants from there, folded here
(print (scale 7) " " (scale 1/7) " " (next maximum) " " (half-of 7) " " (half-of maximum))
(print (fact 25) " " (with-huge (+ maximum maximum)) " " (square 3))

(print (add 1 2) " " (attempt (lambda () (add maximum 1))))
(print (attempt (lambda () (add huge 1))) "; " (attempt over) "; " (beyond))
(print (same? huge (expt 2 100)) " " (same? huge (+ huge 1)) " " (same? third (/ 2 6)) " " (same? third 1))
(print (count-of (list huge (expt 2 100) third 1/3 5 5 below)) " " (show (list huge third)))
(print (symbol? plain-half) " " (eq? plain-half (string->symbol "1/2")) " " (number? 1/2))
(print (read-from-string "1/2 123456789012345678901234567890") " " (quotient huge maximum))
