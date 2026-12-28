;; Names and constants with characters that mean something in DOT or HTML.
(import (scheme base) (scheme write))
(define (|a "strange" \\ na&me </pre> <é λ>| x) (if (pair? x) (string-append (car x) "\"</pre><script>&amp;\\l\n") #\"))
(define |two
lines| (lambda (|x "| |&lt;|) (|a "strange" \\ na&me </pre> <é λ>| (list |x "| |&lt;|))))
(write (|two\nlines| "a" "b"))
