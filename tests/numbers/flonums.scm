(exact-numbers)
;; Formulas and loops in which flonums and other numbers mix. The compiler keeps the flonums in registers, and
;; makes a version of its own for what follows if a number turns out to be one (src/improve.scm). Here are 20
;; random procedures; each must give what a small interpreter computes with the procedures of the library.
(include "../lib/check.scm")

;; (random-procedures n seed): a list of (procedure first second third), for the texts of three formulas:
;; the procedure takes x, y and z, and repeats s, t = second, third three times, from s = first and t = z.
(define-macro (random-procedures n seed)
  (define (random n) (set! seed (remainder (+ (* seed 1103515) 12345) 2147483648)) (remainder (quotient seed 1024) n))
  (define (pick l) (list-ref l (random (length l))))
  (define (formula depth names)
    (define (part) (formula (- depth 1) names))
    (cond ((= depth 0) (if (= (random 4) 0) (pick '(0 1 -3 2.5 0.0 -0.5 1e300 1152921504606846975)) (pick names)))
          ((= (random 5) 0) (list 'if (list (pick '(< > <= >= =)) (part) (part)) (part) (part)))
          ((= (random 6) 0) (list '/ (part) (pick '(2 3 -7 0.5 3.0))))
          (else (list (pick '(+ - *)) (part) (part)))))
  (define (one _)
    (let ((a (formula 2 '(x y z))) (b (formula 2 '(x y s t))) (c (formula 2 '(s t y z))))
      `(list (lambda (x y z)
               (let loop ((i 0) (s ,a) (t z)) (if (= i 3) (list s t) (loop (+ i 1) ,b ,c))))
             ',a ',b ',c)))
  `(list ,@(map one (iota n))))

(define operations (list (cons '+ +) (cons '- -) (cons '* *) (cons '/ /) (cons '< <) (cons '> >) (cons '<= <=) (cons '>= >=) (cons '= =)))
(define (value e names)
  (cond ((symbol? e) (cdr (assq e names)))
        ((not (pair? e)) e)
        ((eq? (car e) 'if) (value (if (value (cadr e) names) (caddr e) (cadddr e)) names))
        (else (apply (cdr (assq (car e) operations)) (map (lambda (e) (value e names)) (cdr e))))))
(define (expected formulas x y z)
  (define (names s t) (map cons '(x y z s t) (list x y z s t)))
  (let loop ((i 0) (s (value (car formulas) (names 0 0))) (t z))
    (if (= i 3) (list s t) (loop (+ i 1) (value (cadr formulas) (names s t)) (value (caddr formulas) (names s t))))))

(define (text l) (map number->string l))                  ; tells 0.0 from -0.0 and 0, and there is only one +nan.0
(define arguments (list 0 2 -5 1.5 -0.0 1e-3 1/3 1152921504606846975 (expt 3 50)))
(define count 0)
(for-each (lambda (p)
            (for-each (lambda (x)
              (for-each (lambda (y)
                (let ((z (list-ref arguments (remainder count (length arguments)))))
                  (set! count (+ count 1))
                  (if (not (equal? (text ((car p) x y z)) (text (expected (cdr p) x y z))))
                      (begin (print "wrong: " (list x y z) " " (cdr p)) (check ((car p) x y z) (expected (cdr p) x y z))))))
                arguments)) arguments))
          (random-procedures 20 12345))
(check count 1620)

;; An operand that is a flonum the first time only, and one that never is
(define (sum f n) (let loop ((k 0) (sum 0.0)) (if (= k n) sum (loop (+ k 1) (+ sum (f k))))))
(define (sum-exactly f n) (let loop ((k 0) (sum 0)) (if (= k n) sum (loop (+ k 1) (+ sum (* 2 (f k)))))))
(check (sum (lambda (k) (if (= k 0) 0.5 (/ k 2))) 5) 5.5)
(check (sum (lambda (k) (expt 10 k)) 20) 11111111111111111111.0)
(check (sum-exactly (lambda (k) (/ 1 (+ k 1))) 4) 25/6)
(check (sum-exactly (lambda (k) (if (= k 3) 0.25 k)) 5) 14.5)
(check (sum-exactly (lambda (k) (expt 2 60)) 3) 6917529027641081856)
(define (wrong x) (* 2.0 (+ x 0.5)))
(check-error (wrong 'a) "a")

(finish)
