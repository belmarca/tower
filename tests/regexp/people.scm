; Procedures that only people call must be there when they look for an error: nothing mentions show-state.
(include-library "regexp")
(define (show-state x) (string-append "state " (number->string x)))
(define (step x) (if (regexp-search (regexp "b") x) (car x) 0))
(print "before")
(if (pair? (command-line)) (step "abc"))
