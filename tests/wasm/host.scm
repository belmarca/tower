;; Host procedures with a body for each target: C, and for WebAssembly an expression in the core language. docs/HOST.md
(import (scheme base) (scheme write) (tower host))
(define (show x) (write x) (newline))
(host-declare (c "#include <stdlib.h>") (wasm ""))
(define-host (words (x any)) int (c "(int)(((unsigned long *)(x - 2))[0] >> 16)") (wasm "(%vector-length x)"))
(define-host (add (x double) (y double)) double (c "x + y") (wasm "(+ x y)"))
(define-host (real-path (path string)) (maybe (owned string)) (c "realpath(path, NULL)") (wasm "(let ((r (%real-path path))) (if (fixnum? r) #f r))"))
(define-host-constant answer int (c "42") (wasm "42"))
(show (words (vector 1 2 3))) (show (add 1.5 2.5)) (show (real-path "/usr/../usr")) (show (real-path "/no/such/file")) (show answer)
