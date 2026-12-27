;; Finds good values for the thresholds in lib/digits.scm and lib/integers.scm: for each,
;; tries several, and shows how long some operations take, relative to the best one.
;; Run it alone, on a machine that has nothing else to do:
;;
;;     bin/tower tests/numbers/tune.scm -o build/tune && build/tune

(include "../../lib/digits.scm")
(include "../../lib/integers.scm")

(define state 1)
(define (random-digits n)
  (let ((x (%make-digits n)))
    (%loop (i 0 n)
      (set! state (wrap+ (wrap* state 880753656798294137) 7))
      (%digit-set! x i (bitwise-and (bitwise-xor state (shift-right state 30)) 1152921504606846975)))
    (%digit-set! x (- n 1) (bitwise-or (%digit-ref x (- n 1)) 576460752303423488))
    x))

(define (time-of f)                     ; nanoseconds, the best of several
  (let count ((n 1))
    (let ((start (%clock)))
      (do ((i 0 (+ i 1))) ((= i n)) (f))
      (if (< (- (%clock) start) 1000000)
          (count (* 2 n))
          (let loop ((k 0) (best 1e30))
            (if (= k 7) best
                (let ((start (%clock)))
                  (do ((i 0 (+ i 1))) ((= i n)) (f))
                  (loop (+ k 1) (min best (/ (fixnum->flonum (- (%clock) start)) n))))))))))

;; (tune variable values operations): operations: ((name . thunk) ...)
(define-macro (tune variable values operations)
  `(let ((old ,variable))
     (print ',variable " (now " old ")")
     (for-each
      (lambda (operation)
        (let* ((times (map (lambda (v) (set! ,variable v) (time-of (cdr operation))) ,values)) (best (apply min times)))
          (display "    ") (display (car operation)) (display ":")
          (for-each (lambda (v t) (display "  ") (display v) (display ":")
                      (display (/ (fixnum->flonum (flonum->fixnum (* 100. (/ t best)))) 100.)))
                    ,values times)
          (newline)))
      ,operations)
     (set! ,variable old)))

(define (product n) (let ((a (random-digits n)) (b (random-digits n))) (cons n (lambda () (%integer* a b)))))
(define (square n) (let ((a (random-digits n))) (cons n (lambda () (%integer* a a)))))
(define (division m n) (let ((a (random-digits m)) (b (random-digits n))) (cons (cons m n) (lambda () (%integer-divide a b)))))
(define (printing n) (let ((a (random-digits n))) (cons n (lambda () (%integer->string a 10)))))
(define (reading n) (let ((s (%integer->string (random-digits n) 10))) (cons n (lambda () (%text->integer s 0 (string-length s) 10)))))
(define (power n)
  (let ((m (random-digits n)) (a (random-digits n)))
    (%digit-set! m 0 (bitwise-or 1 (%digit-ref m 0)))
    (cons n (lambda () (%power-modulo a 1000000 m)))))

(tune %karatsuba-from '(24 32 40 48 56 64 80) (map product '(60 90 128 200 280)))
(tune %square-karatsuba-from '(32 48 64 80 96 128) (map square '(90 128 200 280)))
(tune %transform-from '(200 300 400 500 600 700 800 1100) (map product '(300 420 510 600 760 1000)))
(tune %square-transform-from '(200 300 400 500 600 700 800 1100) (map square '(300 420 510 600 760 1000)))
(tune %recursive-division-from '(30 50 70 90 120 160) (list (division 200 100) (division 400 200) (division 1000 500) (division 3000 300)))
(tune %inversion-from '(1000 2000 3000 4000 6000 100000) (list (division 3000 1500) (division 5000 2500) (division 10000 5000) (division 20000 10000)))
(tune %repeated-inversion-from '(300 500 800 1200 2000 100000) (list (division 8000 400) (division 8000 800) (division 20000 1500) (printing 5000)))
(tune %printing-by-hand-to '(6 10 15 20 30) (map printing '(20 60 200 1000)))
(tune %reading-by-hand-to '(20 30 40 60 80 120) (map reading '(60 100 200 1000)))
(tune %montgomery-to '(30 60 100 150 200 300) (map power '(50 100 150 200 300)))
