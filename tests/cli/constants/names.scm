;; Variables found by names that no code mentions.
(define (find . l) (symbol-value (string->symbol (string-append* l))))
(print (find "%test-" "unused") " " (find "%test-" "table") " " (symbol-bound? (string->symbol (string-append "%test-" "zork"))))
(print (eq? (find "%test-" "table") (eval-core '(call (global test-table)))) " " (eval-core '(global %test-sum)))
