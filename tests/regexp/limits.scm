; A pattern with more than 2^12 states, and a text that needs most of them: limits.py looks at the memory.
(use "dates.scm")
(include-library "regexp")
(define constant (regexp "(a|b)*a(a|b){12}c"))        ; too large for the compiler: it leaves this for later
(define s (make-string (string->number (car (command-line))) 97))
(let loop ((i 0) (x 1))
  (when (< i (string-length s))
    (byte-set! s i (+ 97 (modulo (quotient x 65536) 2)))
    (loop (+ i 1) (modulo (+ (* x 1664525) 1013904223) 4294967296))))
(print (constant s 0))
(if (not (equal? (dates "on 3-14 and 5-1") '("3-14" "5-1"))) (error "the module does not work"))
