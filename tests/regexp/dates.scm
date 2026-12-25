; A module that uses regular expressions, and makes some for others.
(export date dates at-run-time)
(include-library "regexp")
(define date (regexp "(\\d+)-(\\d+)"))
(define (dates s) (map match-text (regexp-matches date s)))
(define (at-run-time pattern) (regexp pattern))
