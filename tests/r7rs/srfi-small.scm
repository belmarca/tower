;; SRFI 2: and-let*, 26: cut and cute, 28: format
(import (scheme base) (srfi 2) (srfi 26) (srfi 28) (check))

(define (look-up key l) (and-let* ((x (assq key l))) (cdr x)))
(check (list (look-up 'b '((a . 1) (b . 2))) (look-up 'c '())) => '(2 #f))
(check (list (and-let* ()) (and-let* () 1 2) (and-let* ((x 1))) (and-let* ((x #f))) (and-let* ((3))) (let ((x 4)) (and-let* (x))) (let ((x #f)) (and-let* (x) 1)))
       => '(#t 2 1 #f 3 4 #f))
(check (map (lambda (x) (and-let* (((number? x)) (y (- x 1)) (z y) ((positive? z)) (y (* 2 z))) (define r (list x z y)) r)) '(a 1 5)) => '(#f #f (5 4 8)))
(check (let ((n 0)) (and-let* ((x #f) ((begin (set! n 1) #t))) x) n) => 0)

(check (list ((cut cons (+ 1 2) <>) 4) ((cut list 1 <> 3 <> 5) 2 4) ((cut list)) ((cut list 1 <> 3 <...>) 2 4 5) ((cut <> <> 1) list 2)) => '((3 . 4) (1 2 3 4 5) () (1 2 3 4 5) (2 1)))
(check (map (cut * 2 <>) '(1 2 3)) => '(2 4 6))
(check ((cut <> 1 <...>) + 2 3) => 6)
(define count 0)
(define (next) (set! count (+ count 1)) count)
(check (let ((f (cut list (next) <>))) (let* ((a (f 'a)) (b (f 'b))) (list a b))) => '((1 a) (2 b)))
(check (let ((f (cute list (next) <>))) (let* ((a (f 'a)) (b (f 'b))) (list a b))) => '((3 a) (3 b)))
(check (list ((cute list 1 <> (+ 1 2) <...>) 2 4 5) ((cute <> 1) -) ((cute list))) => '((1 2 3 4 5) -1 ()))
(check (let ((x 1)) ((cut list x <> x <>) 2 3)) => '(1 2 1 3))

(check (format "Hello, ~a" "World!") => "Hello, World!")
(check (format "Error, list is too short: ~s~%" '(one "two" 3)) => "Error, list is too short: (one \"two\" 3)\n")
(check (list (format "") (format "~~~a~~" "é") (format "~s~a" #\a #\b)) => '("" "~é~" "#\\ab"))
(check-error (format "~a"))
(check-error (format "~a" 1 2))
(check-error (format "~x" 1))
(check-error (format "~"))

(finish)
