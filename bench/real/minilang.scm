;;; An interpreter for a small imperative language with closures. The programs are S-expressions; environments are records
;;; with a parent; `return' and `break' are continuations; errors in the interpreted program are conditions with a message.

(import (scheme base) (scheme cxr) (scheme write) (srfi 1))

;;; ---- Environments and functions

(define-record-type environment
  (make-environment bindings parent)
  environment?
  (bindings environment-bindings set-environment-bindings!)
  (parent environment-parent))

(define-record-type function
  (make-function name parameters body environment)
  function?
  (name function-name)
  (parameters function-parameters)
  (body function-body)
  (environment function-environment))

(define-record-type primitive
  (make-primitive name arity procedure)
  primitive?
  (name primitive-name)
  (arity primitive-arity)
  (procedure primitive-procedure))

(define-record-type language-error
  (make-language-error message about)
  language-error?
  (message language-error-message)
  (about language-error-about))

(define (complain message about) (raise (make-language-error message about)))

(define (lookup name env)
  (if (not env)
      (complain "unknown variable" name)
      (or (assq name (environment-bindings env))
          (lookup name (environment-parent env)))))

(define (define-variable! name value env)
  (let ((binding (assq name (environment-bindings env))))
    (if binding
        (set-cdr! binding value)
        (set-environment-bindings! env (cons (cons name value) (environment-bindings env))))))

(define (extend env names values)
  (make-environment (map cons names values) env))

;;; ---- Evaluation

;; The value of an expression. Statements are expressions, too; those without a value give nil.
(define (evaluate x env return break)
  (define (value x) (evaluate x env return break))
  (cond
   ((symbol? x) (cdr (lookup x env)))
   ((not (pair? x)) x)
   (else
    (case (car x)
      ((quote) (cadr x))
      ((set)
       (let ((binding (lookup (cadr x) env)))
         (set-cdr! binding (value (caddr x)))
         'nil))
      ((var)
       (define-variable! (cadr x) (value (caddr x)) env)
       'nil)
      ((if)
       (cond ((true? (value (cadr x))) (value (caddr x)))
             ((pair? (cdddr x)) (value (cadddr x)))
             (else 'nil)))
      ((do) (evaluate-body (cdr x) (extend env '() '()) return break))
      ((while)
       (call-with-current-continuation
        (lambda (break)
          (let loop ()
            (when (true? (value (cadr x)))
              (evaluate-body (cddr x) (extend env '() '()) return break)
              (loop)))))
       'nil)
      ((break) (break 'nil))
      ((return) (return (value (cadr x))))
      ((fun) (make-function 'anonymous (cadr x) (cddr x) env))
      ((def)
       (define-variable! (caadr x) (make-function (caadr x) (cdadr x) (cddr x) env) env)
       'nil)
      ((and) (every-true (cdr x) value))
      ((or) (any-true (cdr x) value))
      ((try)
       (guard (e ((language-error? e)
                  (evaluate (cadddr x) (extend env (caddr x) (list (language-error-message e))) return break)))
         (value (cadr x))))
      (else
       (let ((f (value (car x))))
         (call f (map value (cdr x)))))))))

(define (true? value) (not (or (eq? value #f) (eq? value 'nil))))

(define (every-true tests value)
  (cond ((null? tests) #t)
        ((null? (cdr tests)) (value (car tests)))
        ((true? (value (car tests))) (every-true (cdr tests) value))
        (else #f)))

(define (any-true tests value)
  (and (pair? tests)
       (let ((v (value (car tests))))
         (if (true? v) v (any-true (cdr tests) value)))))

(define (evaluate-body body env return break)
  (let loop ((body body) (last 'nil))
    (if (null? body)
        last
        (loop (cdr body) (evaluate (car body) env return break)))))

(define (no-break value) (complain "break outside of a loop" value))

(define (call f arguments)
  (cond
   ((primitive? f)
    (if (or (not (primitive-arity f)) (= (primitive-arity f) (length arguments)))
        (apply (primitive-procedure f) arguments)
        (complain "wrong number of arguments" (primitive-name f))))
   ((function? f)
    (if (= (length (function-parameters f)) (length arguments))
        (let ((env (extend (function-environment f) (function-parameters f) arguments)))
          (call-with-current-continuation
           (lambda (return) (evaluate-body (function-body f) env return no-break))))
        (complain "wrong number of arguments" (function-name f))))
   (else (complain "not a function" f))))

;;; ---- The library of the language

(define (numeric name operation)
  (make-primitive name 2
                  (lambda (a b)
                    (if (and (number? a) (number? b))
                        (operation a b)
                        (complain "not a number" name)))))

(define (divide a b)
  (cond ((and (exact? b) (zero? b)) (complain "division by zero" a))
        ((and (exact-integer? a) (exact-integer? b)) (floor-quotient a b))
        (else (/ a b))))

(define (index-check v i)
  (unless (and (vector? v) (exact-integer? i) (< -1 i (vector-length v)))
    (complain "bad index" i)))

(define (to-string value)
  (cond ((string? value) value)
        ((symbol? value) (symbol->string value))
        ((number? value) (number->string value))
        ((boolean? value) (if value "true" "false"))
        ((null? value) "[]")
        ((pair? value)
         (string-append "[" (to-string (car value))
                        (apply string-append (append-map (lambda (v) (list " " (to-string v))) (cdr value)))
                        "]"))
        (else "?")))

(define output '())

(define (global-environment)
  (define-values (names contents)
    (unzip2
     `((+ ,(numeric '+ +)) (- ,(numeric '- -)) (* ,(numeric '* *)) (/ ,(numeric '/ divide))
       (% ,(numeric '% (lambda (a b) (if (eqv? b 0) (complain "division by zero" a) (floor-remainder a b)))))
       (< ,(numeric '< <)) (> ,(numeric '> >)) (<= ,(numeric '<= <=))
       (= ,(make-primitive '= 2 equal?))
       (not ,(make-primitive 'not 1 (lambda (v) (not (true? v)))))
       (cons ,(make-primitive 'cons 2 cons))
       (first ,(make-primitive 'first 1 (lambda (l) (if (pair? l) (car l) (complain "empty list" l)))))
       (rest ,(make-primitive 'rest 1 (lambda (l) (if (pair? l) (cdr l) (complain "empty list" l)))))
       (empty? ,(make-primitive 'empty? 1 null?))
       (list ,(make-primitive 'list #f list))
       (array ,(make-primitive 'array 2 make-vector))
       (get ,(make-primitive 'get 2 (lambda (v i) (index-check v i) (vector-ref v i))))
       (put ,(make-primitive 'put 3 (lambda (v i x) (index-check v i) (vector-set! v i x) 'nil)))
       (concat ,(make-primitive 'concat #f (lambda parts (apply string-append (map to-string parts)))))
       (size ,(make-primitive 'size 1 string-length))
       (print ,(make-primitive 'print #f
                               (lambda parts
                                 (set! output (cons (apply string-append (map to-string parts)) output))
                                 'nil))))))
  (extend #f names contents))

(define (unzip2 pairs) (values (map car pairs) (map cadr pairs)))

(define (run program)
  (set! output '())
  (let* ((env (global-environment))
         (result (guard (e ((language-error? e)
                            (string-append "error: " (language-error-message e) ": " (to-string (language-error-about e)))))
                   (to-string (evaluate-body program env (lambda (v) v) no-break)))))
    (for-each (lambda (line) (display "  ") (display line) (newline)) (reverse output))
    (display "=> ") (display result) (newline)))

;;; ---- Programs in the language

(define functions
  '((def (fib n) (if (< n 2) (return n)) (+ (fib (- n 1)) (fib (- n 2))))
    (print "fib " (fib 23))
    (def (map f l) (if (empty? l) l (cons (f (first l)) (map f (rest l)))))
    (def (range a b) (if (< a b) (cons a (range (+ a 1) b)) (list)))
    (def (fold f z l)
      (while (not (empty? l)) (set z (f z (first l))) (set l (rest l)))
      z)
    (def (compose f g) (fun (x) (f (g x))))
    (var add (fun (n) (fun (x) (+ x n))))
    (var total 0)
    (var k 0)
    (while (< k 150)
      (set total (+ total (fold + 0 (map (compose (add 1) (add k)) (range 0 100)))))
      (set k (+ k 1)))
    (print "total " total)
    (map (fun (x) (* x x)) (range 0 10))))

(define primes
  '((def (sieve n)
      (var composite (array (+ n 1) false))
      (var i 2)
      (var found (list))
      (while (<= i n)
        (if (not (= (get composite i) true))
            (do (set found (cons i found))
                (var j (* i i))
                (while (<= j n)
                  (put composite j true)
                  (set j (+ j i)))))
        (set i (+ i 1)))
      found)
    (var true (= 1 1))
    (var false (= 1 2))
    (var l (sieve 12000))
    (var n 0)
    (while true
      (if (empty? l) (break))
      (set n (+ n 1))
      (set l (rest l)))
    n))

(define sorting
  '((var seed 42)
    (def (random n) (set seed (% (+ (* seed 1103) 12345) 65536)) (% seed n))
    (def (sort v low high)
      (if (<= high low) (return nil))
      (var pivot (get v high))
      (var i low)
      (var j low)
      (while (< j high)
        (if (< (get v j) pivot)
            (do (var t (get v i)) (put v i (get v j)) (put v j t) (set i (+ i 1))))
        (set j (+ j 1)))
      (put v high (get v i))
      (put v i pivot)
      (sort v low (- i 1))
      (sort v (+ i 1) high))
    (var nil (list))
    (var n 1500)
    (var v (array n 0))
    (var i 0)
    (while (< i n) (put v i (random 10000)) (set i (+ i 1)))
    (sort v 0 (- n 1))
    (var ordered 1)
    (set i 1)
    (while (< i n) (if (< (get v i) (get v (- i 1))) (set ordered 0)) (set i (+ i 1)))
    (print "ordered: " ordered ", smallest " (get v 0) ", largest " (get v (- n 1)))
    (var text "")
    (set i 0)
    (while (< i 60) (set text (concat text (get v (* i 20)) " ")) (set i (+ i 1)))
    (size text)))

(define failures
  '((def (safe f) (try (f) (message) (concat "caught: " message)))
    (var count 0)
    (var i 0)
    (while (< i 4000)
      (if (= (safe (fun () (/ i (% i 3)))) "caught: division by zero") (set count (+ count 1)))
      (set i (+ i 1)))
    (print count " divisions by zero")
    (print (safe (fun () (first (list)))) "; " (safe (fun () (undefined 1))) "; " (safe (fun () (safe 1 2))))
    (get (array 3 0) 3)))

(define (main rounds)
  (do ((k 0 (+ k 1))) ((= k rounds))
    (for-each run (list functions primes sorting failures))))

(main 6)
