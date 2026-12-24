;;; Speed of the main parts of the library, in nanoseconds per operation.
;;; Usage: bench.scm FILE, some large source file, for the reader.
(include "../../lib/all.scm")
(include "../../lib/eval.scm")

;; Run (thunk), which performs n operations, for at least 0.2 s.
(define (measure name n thunk)
  (let loop ((rounds 1))
    (let ((start (%clock)))
      (do ((i 0 (+ i 1))) ((= i rounds)) (thunk))
      (let ((time (- (%clock) start)))
        (if (< time 200000000)
            (loop (* rounds 2))
            (print (/ (round (/ time (* rounds n 0.1))) 10.) " ns  " name))))))

(define numbers (iota 10000))
(define symbols (map (lambda (i) (symbol-append "name" (number->string i))) numbers))
(define strings (map symbol->string symbols))
(define (fill keys) (let ((t (make-table))) (for-each (lambda (k) (table-set! t k 1)) keys) t))
(define (look-up t keys) (for-each (lambda (k) (table-ref t k #f)) keys))
(define shuffled (map (lambda (i) (remainder (* i 7919) 10007)) numbers))
(define-record variable name)

(let ((text (read-file (car (command-line)))) (path (car (command-line))))
  (let ((data (read-from-string text)) (n (string-length text)))
    (measure "read, per byte" n (lambda () (read-from-string text)))
    (measure "write, per byte" n (lambda () (write data (open-output-string))))
    (measure "read-line, per byte" n
             (lambda () (let ((p (open-input-file path)))
                          (let loop () (unless (eof-object? (read-line p)) (loop)))
                          (close-port p))))
    (measure "read-char, per byte" n
             (lambda () (let ((p (open-input-string text))) (let loop () (unless (eof-object? (read-char p)) (loop))))))
    (measure "equal?, per byte of text" n (let ((copy (read-from-string text))) (lambda () (equal? data copy))))))
(measure "table-set!, new symbol" 10000 (lambda () (fill symbols)))
(measure "table-set!, new fixnum" 10000 (lambda () (fill numbers)))
(measure "table-set!, new string" 10000 (lambda () (fill strings)))
(measure "table-ref, symbol" 10000 (let ((t (fill symbols))) (lambda () (look-up t symbols))))
(measure "table-ref, fixnum" 10000 (let ((t (fill numbers))) (lambda () (look-up t numbers))))
(measure "table-ref, string" 10000 (let ((t (fill strings))) (lambda () (look-up t strings))))
(measure "sort, per element of 10000" 10000 (lambda () (sort shuffled <)))
(measure "map" 10000 (lambda () (map (lambda (x) x) numbers)))
(measure "append" 10000 (lambda () (append numbers '(1))))
(measure "number->string, fixnum" 10000 (lambda () (for-each number->string numbers)))
(measure "number->string, 3 digits" 10000 (let ((l (map (lambda (i) (/ i 100.)) numbers))) (lambda () (for-each number->string l))))
(measure "number->string, 17 digits" 100 (let ((l (map (lambda (i) (/ (+ i 1.) 7.)) (iota 100)))) (lambda () (for-each number->string l))))
(measure "string->number, 17 digits" 100 (let ((l (map (lambda (i) (number->string (/ (+ i 1.) 7.))) (iota 100)))) (lambda () (for-each string->number l))))
(measure "sin" 10000 (lambda () (for-each sin numbers)))
(measure "try, no error" 1000 (lambda () (do ((i 0 (+ i 1))) ((= i 1000)) (try (lambda () i) list))))
(measure "try, error" 1000 (lambda () (do ((i 0 (+ i 1))) ((= i 1000)) (try (lambda () (raise i)) list))))
(let ((fib (make-variable 'fib)) (n (make-variable 'n)))
  (measure "eval-core, per call of fib" 21891
           (lambda ()
             (eval-core `(letrec ((,fib (lambda fib (,n) #f
                                          (if (prim < ,n '2) ,n
                                              (prim + (call ,fib (prim - ,n '1)) (call ,fib (prim - ,n '2)))) #f)))
                           (call ,fib '20))))))
(exit 0)
