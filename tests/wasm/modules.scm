;;; Side modules (docs/SIDE-MODULES.md): this program is compiled with --with-modules, the files in modules/ as modules for it, and the
;;; output must be modules.out. The argument is the directory with the .wasm files of the modules.
(import (scheme base) (scheme write) (scheme process-context) (only (tower core) %load-module))

(define (load name)
  (let ((found (%load-module (string->utf8 (string-append (cadr (command-line)) "/" name ".wasm")))))
    (if (symbol? found) (begin (display "not loaded") (newline))
        (for-each (lambda (run) (run)) found))))
(define (twice x) (* 2 x))                                              ; called by the module
(define kept (list 'program "string" 1.5))                              ; read by it
(define (churn n)                                                       ; many collections
  (let loop ((i 0) (l '())) (if (< i n) (loop (+ i 1) (if (= (remainder i 1000) 0) '() (cons (make-vector 4 i) l))) (length l))))
(define (call-with f) (+ 1 (f 4)))
;; Symbols in the program's constants; the modules have the same ones in theirs, and take these.
(define words '(alpha beta #(gamma (delta . alpha))))
(define (kind-of x) (case x ((alpha) 1) ((beta gamma) 2) (else 3)))

(load "no-such-module")
(load "foreign")                                                        ; a module for another program: refused
(load "side")
(load "side")                                                           ; once only
(churn 2000000)
(display (side-procedure 20)) (newline)
(side-check)
(churn 2000000)
(side-check)                                                            ; what the module keeps has been moved, and is still there
(display (call-with side-square)) (newline)                             ; a closure of the module, called by the program
(display (map side-square (list 1 2 3))) (newline)
(load "second")                                                         ; it uses the first one
(second-check)
(symbols-check)
(display (list (eq? (car words) (car side-words)) (eq? (string->symbol "epsilon") (cadr side-words)) (map kind-of side-words))) (newline)
(side-outer 1)                                                          ; an error in the module: its backtrace
