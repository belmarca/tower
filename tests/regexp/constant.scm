; Only loops and tests may be left: no list, no vector but the match, no %re-run.
(include-library "regexp")
(define word (regexp "([a-c]+)-"))
(print (word "xab-" 0))
