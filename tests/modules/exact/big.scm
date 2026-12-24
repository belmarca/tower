;; Constants that are no fixnums, exported: they go through the text of the interface.
(exact-numbers)
(export huge below third table scale next fact with-huge half-of maximum square)
(define huge 1267650600228229401496703205376)            ; 2^100
(define below -1152921504606846977)                      ; the first below the fixnums
(define third 1/3)
(define maximum 1152921504606846975)                     ; the last fixnum
(define table '(1/2 (1000000000000000000000 . -7/3) #(2.5 99999999999999999999)))
(define (scale x) (* x 1000000000000000000000))          ; small: inlined, with its constant
(define (next x) (+ x 1))                                ; inlined, where + may be another one
(define (half-of x) (* x 1/2))
(define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))
(define-macro (with-huge x) `(list ,x 1267650600228229401496703205376 -5/7))
(define (square x) (list 'square x))                     ; the library has another one
