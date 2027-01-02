;; values.scm: several values are one object in Gambit; the forms of R7RS for several take it apart.
;; Each question is (show n datum). run.py compiles this with Tower --gambit and compares with values.txt, Gambit's answers.

(define (show n x)
  (write n) (display " ") (write x) (newline))

(define-values (a b) (values 1 2))
(define-values (c . d) (values 3 4 5))
(define-values e (values 6 7))
(define-values (f) 8)

(show 1 (list a b c d e f))
(show 2 (let () (define-values (a b) (values 2 1)) (list a b)))
(show 3 (let-values (((a b) (values 1 2)) ((c) 3) (d (values 4 5))) (list a b c d)))
(show 4 (let*-values (((a . b) (values 1 2 3)) (c (values a b))) c))
(show 5 (call-with-values (lambda () (values 1 2)) list))
