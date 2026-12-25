;; Macros with the names of procedures: the library's macros are compiled without them, when they are
;; first used, whether the program has taken their names or not.
(export keywords)
(define-macro (list x) x)
(define-macro (map x) x)
(define-macro (while x) x)
(define-macro (car x) `(vector 'macro ,x))
(define (keywords)
  (vector (while (list 3)) (car (map 4)) (let-values (((a b) (values 5 6))) b) (match '(7 8) ((a b) b))
          (do ((i 0 (+ i 1))) ((= i 2) i)) (case 'x ((x) 'found) (else 'not-found))))
