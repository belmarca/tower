;;; modules.scm -- side modules (docs/SIDE-MODULES.md): wait for their files while other threads run, then run each once.
;;; Only programs for WebAssembly that are built for modules (--with-modules, --base) have it.

(define %imports '())                   ; (path . #(thread mutex done?)) of those that run or have run
(define %imports-lock (new-mutex))

;; paths: of .wasm files, in the order in which they have to run. All are fetched at once. A thread that comes while another one runs a
;; module waits for it; one of the two modules that import each other finds the first one as far as it is.
(define (%import-modules paths)
  (for-each %fetch-module paths)
  (for-each %await-module paths)
  (for-each %import-module paths))

;; A list for a path: only fetched.
(define (%fetch-module path) (%load-module (list path)))

;; The loader starts to fetch it, unless it has: then the number of a promise, waited for as a file is (see lib/js.scm); 0 when it is there.
(define (%await-module path)
  (let ((n (%fetch-module path)))
    (if (> n 0) (begin (wait-for-input (+ #x1000000 n)) (%await-module path)))))

(define (%import-module path)
  (mutex-lock! %imports-lock)
  (let ((entry (assoc path %imports)))
    (if entry
        (let ((state (cdr entry)))
          (mutex-unlock! %imports-lock)
          (if (not (or (vector-ref state 2) (eq? (vector-ref state 0) (current-thread))))
              (begin (mutex-lock! (vector-ref state 1))
                     (mutex-unlock! (vector-ref state 1))
                     (%import-module path))))           ; if it failed, we try again
        (let ((state (vector (current-thread) (new-mutex) #f)))
          (mutex-lock! (vector-ref state 1))
          (set! %imports (cons (cons path state) %imports))
          (mutex-unlock! %imports-lock)
          (%on-error
           (lambda ()
             (%await-module path)       ; again: a fetch that failed is told once
             (let ((found (%load-module path)))
               (if (symbol? found) (error "a module cannot be loaded:" (symbol->string found)))
               (for-each (lambda (run) (run)) found)
               (vector-set! state 2 #t))
             (mutex-unlock! (vector-ref state 1)))
           (lambda ()                   ; so that it can be tried again
             (set! %imports (%without state %imports))
             (mutex-unlock! (vector-ref state 1))))))))
(define (%without state l)
  (cond ((null? l) '())
        ((eq? (cdr (car l)) state) (cdr l))
        (else (cons (car l) (%without state (cdr l))))))
