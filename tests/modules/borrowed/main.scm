;; The program has the numbers of the core, a module that it uses has others.
(use "big.scm" huge third next fact scale with-huge maximum)
(define (attempt f) (try f (lambda (c) (condition->string c))))
(print (attempt (lambda () (+ maximum 1))) "; " (next maximum) " " (scale 3) " " (fact 22) " " huge " " third)
(print (attempt (lambda () (* huge 2))) "; " (attempt (lambda () (quotient 7 third))))
(print (eqv? (next maximum) (next maximum)) " " (equal? (list (fact 22)) (list (fact 22))) " " (eqv? huge third))
(print (with-huge (symbol? '1/2)))                       ; in this file, 1/2 is a symbol
(print (map symbol? (read-from-string "1/2 2/3")))       ; nor does the module change what is read
(print (map fixnum? (list 1 huge third)) " " (/ 6 3) " " (/ 1 4))
