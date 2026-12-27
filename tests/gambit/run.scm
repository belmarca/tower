#!/usr/bin/env gsi-script
;; Run a program written in our language on Gambit:
;;
;;     tests/gambit/run.scm program.scm arg...
;;
;; Gambit is not needed to build anything. It is an independent implementation
;; used to cross-check ours, and to bootstrap by a second route. The primitives
;; are in shim.scm, which is compiled on first use if gsc is there: about 5
;; times faster.

(define here (path-directory (path-normalize (car (command-line)))))
(define shim (string-append here "shim.scm"))

(define (compiled-shim)
  (let ((o1 (string-append here "shim.o1")))
    (define (time-of f) (time->seconds (file-last-modification-time f)))
    (if (and (file-exists? o1) (> (time-of o1) (time-of shim)))
        o1
        ;; Compile elsewhere, then move: runs may be concurrent. (The name of
        ;; the object file itself cannot change.)
        (let ((tmp (string-append here ".shim-" (number->string (##os-getpid)))))
          (if (eqv? 0 (shell-command
                       (string-append "mkdir '" tmp "' && gsc -o '" tmp "/shim.o1' '" shim
                                      "' >/dev/null 2>&1 && mv '" tmp "/shim.o1' '" o1
                                      "'; s=$?; rm -rf '" tmp "'; exit $s")))
              o1
              shim)))))

(load (compiled-shim))

(define core '(quote if set! lambda begin let letrec* define define-macro))

(define (load-program path)
  (for-each (lambda (form) (eval-top form (path-directory path)))
            (call-with-input-file (list path: path char-encoding: 'ISO-8859-1)
              (lambda (port)
                ;; To us, foo: is a symbol like any other.
                (input-port-readtable-set! port
                  (readtable-keywords-allowed?-set (input-port-readtable port) #f))
                (read-all port)))))

(define (eval-top form dir)
  (cond ((and (pair? form) (eq? (car form) 'include))
         (load-program (path-expand (cadr form) dir)))
        ((and (pair? form) (eq? (car form) 'begin))
         (for-each (lambda (form) (eval-top form dir)) (cdr form)))
        (else (eval form))))

(define args (cdr (command-line)))
(if (null? args)
    (begin (display "usage: run.scm program.scm arg...\n" (current-error-port)) (exit 64)))
(define u#command-line (let ((rest (cdr args))) (lambda () rest)))
(define program (path-expand (car args)))

(eval '(##namespace ("u#")))
(eval `(##namespace ("" ,@core)))
(eval '(define-macro (letrec . l) (cons 'letrec* l))) ; our letrec is letrec*
(eval '(define-macro (define-primitive . l) '(begin))) ; no words here: who calls it finds it unbound
(with-traps
 (lambda ()
   (load-program program)
   (if (u#symbol-bound? 'exit) (eval '(exit)))))  ; flushes the output buffers
(##exit 0)
