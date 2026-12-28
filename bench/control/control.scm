;;; control.scm -- what programs do with continuations, handlers and dynamic state, one small procedure for each.
;;; Run by run.py, which counts instructions: control NAME N does N of them. See README.md.
(import (scheme base) (scheme case-lambda) (scheme write) (scheme process-context))

(define numbers '(7 1 8 2 9 3 -5 4 6))
(define tree '(((7 . 1) . (8 . 2)) . ((9 . 3) . (-5 . 4))))
(define saved 'nothing)

;; Procedures that the compiler knows nothing about: it cannot see which one is called.
(define unknown (make-vector 4 #f))
(define (each-leaf f t) (if (pair? t) (begin (each-leaf f (car t)) (each-leaf f (cdr t))) (f t)))
(vector-set! unknown 0 each-leaf)
(vector-set! unknown 1 (lambda (k) (set! saved k) 1))
(vector-set! unknown 2 (lambda (k) (k 1)))

;;; Early exits

;; from a loop over a list, and the same if it is not taken
(define (first-below l limit)
  (call/cc (lambda (return) (for-each (lambda (x) (if (< x limit) (return x))) l) #f)))
;; the same without a continuation
(define (first-below-by-hand l limit)
  (let loop ((l l)) (cond ((null? l) #f) ((< (car l) limit) (car l)) (else (loop (cdr l))))))
;; from a recursion that is not a loop
(define (product t)
  (call/cc (lambda (return)
             (let walk ((t t)) (if (pair? t) (* (walk (car t)) (walk (cdr t))) (if (< t 0) (return t) t))))))
;; the same with procedures that are not local, and pass `return' on
(define (product-or-return t return)
  (if (pair? t) (* (product-or-return (car t) return) (product-or-return (cdr t) return)) (if (< t 0) (return t) t)))
(define (product-passing t) (call/cc (lambda (return) (product-or-return t return))))
;; from a procedure that is given, by a procedure that is not known
(define (leaf-below t limit)
  (call/cc (lambda (return) ((vector-ref unknown 0) (lambda (x) (if (< x limit) (return x))) t) #f)))

;;; Whole continuations

(define (capture) (call/cc (vector-ref unknown 1)))      ; somebody keeps it, and returns
(define (throw) (call/cc (vector-ref unknown 2)))        ; somebody calls it
;; capture at each level of a recursion, and return through all of them
(define (nested n) (if (= n 0) 0 (+ 1 (call/cc (lambda (k) (set! saved k) (nested (- n 1)))))))

;; a generator: two stacks that take turns
(define (make-generator t)
  (define return #f)
  (define (next)
    (each-leaf (lambda (x) (call/cc (lambda (rest) (set! next (lambda () (rest #f))) (return x)))) t)
    (return 'end))
  (lambda () (call/cc (lambda (k) (set! return k) (next)))))
(define (sum-of-generator t)
  (let ((g (make-generator t)))
    (let loop ((s 0)) (let ((x (g))) (if (eq? x 'end) s (loop (+ s x)))))))

;; threads in turn, made of a queue of continuations
(define queue-head '())
(define queue-tail '())
(define (enqueue! k)
  (let ((p (list k)))
    (if (null? queue-head) (set! queue-head p) (set-cdr! queue-tail p))
    (set! queue-tail p)))
(define (run-next!) (let ((k (car queue-head))) (set! queue-head (cdr queue-head)) (k #f)))
(define (yield) (call/cc (lambda (k) (enqueue! k) (run-next!))))
(define (run-threads count turns)
  (call/cc (lambda (done)
             (let ((left count))
               (define (thread)
                 (let loop ((i 0)) (when (< i turns) (yield) (loop (+ i 1))))
                 (set! left (- left 1))
                 (if (= left 0) (done 'done) (run-next!)))
               (let start ((i 1)) (when (< i count) (enqueue! (lambda (ignored) (thread))) (start (+ i 1))))
               (thread)))))

;; choice points: a continuation that is entered several times
(define choices '())
(define (choose l)
  (call/cc (lambda (k) (set! choices (cons (cons k (cdr l)) choices)) (car l))))
(define (fail)
  (let* ((top (car choices)) (l (cdr top)))
    (set! choices (if (null? (cdr l)) (cdr choices) (cons (cons (car top) (cdr l)) (cdr choices))))
    ((car top) (car l))))
(define (pythagoras)
  (let* ((a (choose '(1 2 3 4))) (b (choose '(2 3 4))) (c (choose '(4 5))))
    (if (= (+ (* a a) (* b b)) (* c c)) (begin (set! choices '()) c) (fail))))

;;; Handlers

(define (parse x) (if (< x 0) (raise 'negative) (+ x 1)))
(define (guarded x) (guard (e ((symbol? e) e)) (parse x)))               ; no error if x is not negative
(define (guarded-else x) (guard (e (#t 0)) (parse x)))
(define (guarded-twice x) (guard (e ((symbol? e) e)) (guard (e ((string? e) e)) (parse x))))    ; the inner one raises again
(define (escaping x)
  (call/cc (lambda (k) (with-exception-handler (lambda (e) (k e)) (lambda () (parse x))))))
(define (continuable) (with-exception-handler (lambda (e) 1) (lambda () (+ 1 (raise-continuable 'warning)))))

;;; Dynamic state

(define count 0)
(define (wound) (dynamic-wind (lambda () (set! count (+ count 1))) (lambda () count) (lambda () (set! count (- count 1)))))
(define (wound-exit)
  (call/cc (lambda (k)
             (dynamic-wind (lambda () (set! count (+ count 1))) (lambda () (k 1)) (lambda () (set! count (- count 1)))))))
(define parameter (make-parameter 1))
(define (parameters) (parameterize ((parameter 2)) (parameter)))
(define (parameters-10) (parameterize ((parameter 2)) (let loop ((i 0) (n 0)) (if (< i 10) (loop (+ i 1) (+ n (parameter))) n))))
(define (make-counter n)                 ; one procedure for reading and changing, with a variable of its own
  (case-lambda (() n) ((k) (set! n (+ n k)) n) ((k l) (set! n (- n k l)) n)))
(define counters (list (make-counter 1) (make-counter 2)))
(define (clauses) (let ((c (car counters))) (c 5) (c 2 3) (c)))
(define (greeting x . more) (if (pair? more) (cons x (car more)) x))
(define options (list (let ((y 1)) (lambda (x . more) (set! y (+ y 1)) (if (pair? more) (+ x (car more)) x))) greeting))
(define (optional) (let ((f (car options))) (+ (f 1) (f 1 2))))

(define-syntax times
  (syntax-rules () ((_ n e) (let loop ((i n) (x #f)) (if (= i 0) x (loop (- i 1) e))))))

(define kinds
  (list
   (cons "nothing" (lambda (n) (times n 1)))
   (cons "loop-exit" (lambda (n) (times n (first-below numbers 0))))
   (cons "loop-no-exit" (lambda (n) (times n (first-below numbers -9))))
   (cons "loop-by-hand" (lambda (n) (times n (first-below-by-hand numbers 0))))
   (cons "recursion-exit" (lambda (n) (times n (product tree))))
   (cons "passed-on" (lambda (n) (times n (product-passing tree))))
   (cons "unknown-exit" (lambda (n) (times n (leaf-below tree 0))))
   (cons "unknown-no-exit" (lambda (n) (times n (leaf-below tree -9))))
   (cons "capture" (lambda (n) (times n (capture))))
   (cons "throw" (lambda (n) (times n (throw))))
   (cons "nested-10" (lambda (n) (times n (nested 10))))
   (cons "generator-8" (lambda (n) (times n (sum-of-generator tree))))
   (cons "threads-4-turns-10" (lambda (n) (times n (run-threads 4 10))))
   (cons "choices" (lambda (n) (times n (pythagoras))))
   (cons "guard" (lambda (n) (times n (guarded 1))))
   (cons "guard-raise" (lambda (n) (times n (guarded -1))))
   (cons "guard-raise-else" (lambda (n) (times n (guarded-else -1))))
   (cons "guard-raise-again" (lambda (n) (times n (guarded-twice -1))))
   (cons "handler-exit" (lambda (n) (times n (escaping -1))))
   (cons "handler-no-exit" (lambda (n) (times n (escaping 1))))
   (cons "raise-continuable" (lambda (n) (times n (continuable))))
   (cons "dynamic-wind" (lambda (n) (times n (wound))))
   (cons "dynamic-wind-exit" (lambda (n) (times n (wound-exit))))
   (cons "parameterize" (lambda (n) (times n (parameters))))
   (cons "parameter" (lambda (n) (times n (parameter))))
   (cons "parameterize-10" (lambda (n) (times n (parameters-10))))
   (cons "clauses" (lambda (n) (times n (clauses))))
   (cons "optional" (lambda (n) (times n (optional))))))

(let ((arguments (cdr (command-line))))
  (if (null? arguments)
      (for-each (lambda (k) (display (car k)) (newline)) kinds)
      (let ((n (string->number (cadr arguments))) (kind (assoc (car arguments) kinds)))
        (write-string "{\n")                    ; the counter starts here: see run.py
        (flush-output-port)
        (let ((x ((cdr kind) n)))
          (write (if (eq? saved x) 'never x))   ; so somebody reads `saved', or a compiler would leave out what stores it
          (newline)))))
