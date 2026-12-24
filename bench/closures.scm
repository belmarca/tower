;; Arithmetic on Church numerals: the number k is a procedure that takes f to
;; "f applied k times". Creating closures and calling unknown procedures.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (church-zero f) (lambda (x) x))
(define (church-successor a) (lambda (f) (lambda (x) (f ((a f) x)))))
(define (church-add a b) (lambda (f) (lambda (x) ((a f) ((b f) x)))))
(define (church-multiply a b) (lambda (f) (a (b f))))
(define (church-power a b) (b a))

(define (fixnum->church k)
  (if (= k 0)
      church-zero
      (church-successor (fixnum->church (- k 1)))))

(define (church->fixnum a)
  ((a (lambda (x) (+ x 1))) 0))

;; a b + a^b
(define (sample a b)
  (church->fixnum (church-add (church-multiply a b) (church-power a b))))

(define (main n)
  (let loop ((i 0) (sum 0))
    (if (< i n)
        (loop (+ i 1)
              (+ sum (sample (fixnum->church (+ 2 (remainder i 5)))
                             (fixnum->church (+ 1 (remainder i 4))))))
        (begin (display sum) (newline)))))

(main (size-argument 200000))
