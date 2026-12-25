;;; Uses the macros of finder.scm, and has other definitions of the same names.
(use "finder.scm")
(include-library "regexp")

(define (search a b) (list 'my-search a b))
(define date "my date")
(print (find-date "on 3-14") " " (find-late "b+" "abbc") " " (between ", *" "a, b,c") " " (dates-in "1-2 3-4"))
(print (search 1 2) " " date " " (match-text (regexp-search (regexp "c+") "acc")))
