(module-name util-a)
(export a-name evens)
(define (name) 'name-in-a)
(define (a-name) (name))
(define (evens l) (filter even? l))       ; the library's, whatever main.scm calls so
(print "a/util starts")
