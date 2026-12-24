;;; eval.scm -- eval, load and environments.
;;;
;;; Not part of all.scm: only programs that import (scheme eval), (scheme load) or
;;; (scheme repl) contain this, and with it the front end of the compiler.

(include "../../src/prims.scm")
(include "../../src/expand.scm")
(include "../../src/r7rs-names.scm")
(include "../../src/r7rs-syntax.scm")
(include "../../src/r7rs.scm")

;; The expander has global variables: it serves one thread at a time.
(define %expander (new-mutex))

(set! instance "eval:")
(define %environments 0)

;; The import sets are those of an import declaration.
(define (r7:environment . sets)
  (set! %environments (+ %environments 1))
  (let ((module (new-module (string-append "environment" (number->string %environments) ":") #f)))
    (%call-with-mutex %expander (lambda () (import! sets module)))
    module))

(define %interaction-environment #f)
(define (r7:interaction-environment)
  (if (not %interaction-environment)
      (set! %interaction-environment (apply r7:environment (map car r7rs-libraries))))
  %interaction-environment)

(define (r7:scheme-report-environment version) (r7:environment '(scheme r5rs)))
(define (r7:null-environment version)
  (r7:environment '(only (scheme r5rs) ... => _ and begin case cond define define-syntax delay do else if lambda let let*
                    let-syntax letrec letrec-syntax or quasiquote quote set! syntax-rules unquote unquote-splicing)))

;; Importing a library may have loaded it: run its body first.
(define (r7:eval x environment)
  (define (run item)
    (if (eq? (car item) 'define)
        (set-symbol-value! (cadr item) (eval-core (caddr item)))
        (eval-core item)))
  (check-arg module? environment 'eval)
  (let ((items (%call-with-mutex %expander
                 (lambda ()
                   (let* ((items (expand-program (list x) environment)) (libraries (reverse library-items)))
                     (set! library-items '())
                     (append libraries items))))))
    (fold-left (lambda (result item) (run item)) (void) items)))

(define (r7:load path . environment)
  (let ((environment (if (pair? environment) (car environment) (r7:interaction-environment)))
        (saved source-file))
    (set! source-file (text->utf8 path))
    (for-each (lambda (x) (r7:eval x environment)) (read-source-file source-file #f))
    (set! source-file saved)))
