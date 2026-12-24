;; Fibonacci numbers in Rec, whose interpreter is a program of Small, whose interpreter is a
;; program of Tower.
(include "../rec.scm")

;;; interpreted
(define rec-interpreter (run-small (append '(
    (define (run program)
      (lambda (x) (call program (cons x '()))))
    (define (call program values)
      (evaluate (car (cdr program)) (car program) values program))
    (define (evaluate e names values program)
      (if (symbol? e) (look-up e names values)
          (if (pair? e) (operation (car e) (cdr e) names values program)
              e)))
    (define (operation op l names values program)
      (if (eq? op 'self) (call program (all l names values program))
          (let ((a (evaluate (car l) names values program)))
            (if (eq? op 'if)
                (if a (evaluate (car (cdr l)) names values program)
                    (evaluate (car (cdr (cdr l))) names values program))
                (let ((b (evaluate (car (cdr l)) names values program)))
                  (if (eq? op '+) (+ a b)
                      (if (eq? op '-) (- a b)
                          (if (eq? op '*) (* a b)
                              (if (eq? op '<) (< a b)
                                  (= a b))))))))))
    (define (all l names values program)
      (if (null? l) '()
          (cons (evaluate (car l) names values program) (all (cdr l) names values program))))
    (define (look-up x names values)
      (if (eq? x (car names)) (car values) (look-up x (cdr names) (cdr values)))))
  '((lambda (program x) ((run program) x))))))
(print (rec-interpreter '((n) (if (< n 2) n (+ (self (- n 1)) (self (- n 2))))) (string->number "27")))

;;; specialized
(print (rec '((n) (if (< n 2) n (+ (self (- n 1)) (self (- n 2))))) (string->number "27")))

;;; by hand
(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
(print (fib (string->number "27")))
