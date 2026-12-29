;;; cold.scm -- the cold file of a program (--cold, docs/SIDE-MODULES.md): a thread that needs it and finds that it is not there yet waits for
;;; it, while the others run. Only programs for WebAssembly that are split have it.

;; Called by the stub of the procedure in this slot (src/wasm-cold.scm), and returns when the file is there.
(define (%cold-wait slot)
  (let ((n (%load-module slot)))         ; 0: it is there; -1: it cannot be had; else the number of a promise, waited for as a file is
    (cond ((symbol? n)                   ; we run for a call from JavaScript, which cannot wait: the name of the procedure
           (error "the cold part of the program is not there yet, and a procedure that JavaScript calls during a call cannot wait for it; needed by:"
                  (symbol->string n)))
          ((> n 0) (wait-for-input (+ #x1000000 n)) (%cold-wait slot))
          ((= n -2) (error "the cold part is of another build"))
          ((< n 0) (error "the cold part of the program cannot be loaded")))))
