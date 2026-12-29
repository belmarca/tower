;;; cold.scm -- the cold file of a program (--cold, docs/SIDE-MODULES.md): a thread that needs it and finds that it is not there yet waits for
;;; it, while the others run. Only programs for WebAssembly that are split have it.

;; Called by a stub (src/wasm-cold.scm), and returns when the file is there.
(define (%cold-wait)
  (let ((n (%load-module #t)))           ; 0: it is there; -1: it cannot be had; else the number of a promise, waited for as a file is
    (cond ((> n 0) (wait-for-input (+ #x1000000 n)) (%cold-wait))
          ((< n 0) (error "the cold part of the program cannot be loaded")))))
