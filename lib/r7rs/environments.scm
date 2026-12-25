;;; environments.scm -- eval, load and environments, on top of the front end (src/r7rs.scm).

;; The expander has global variables: it serves one thread at a time.
(define %expander (new-mutex))
;; Errors are raised when it has stopped: their handlers may use it again.
(define (%expanding thunk)
  ((%call-with-mutex %expander
     (lambda ()
       (try (lambda () (let ((result (thunk))) (lambda () result)))
            (lambda (c) (lambda () (r7:raise c))))))))

;; The core forms for x, a list of forms; first those of libraries that had to be loaded,
;; also by `environment' before.
(define (expand-with-libraries x module)
  (let* ((items (expand-program x module)) (libraries (reverse library-items)))
    (set! library-items '())
    (append libraries items)))

(define %environments 0)

;; The import sets are those of an import declaration.
(define (r7:environment . sets)
  (set! %environments (+ %environments 1))
  (let ((module (new-module (string-append "environment" (number->string %environments) ":"))))
    (%expanding (lambda () (import! sets module)))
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
  (if (not (module? environment)) (%wrong 'eval "not an environment" environment))
  (let ((items (%expanding (lambda () (expand-with-libraries (list x) environment)))))
    (fold-left (lambda (result item) (run item)) (void) items)))

(define (r7:load path . environment)
  (let ((environment (if (pair? environment) (car environment) (r7:interaction-environment)))
        (saved source-file))
    (set! source-file (%utf8 path 'load))
    (for-each (lambda (x) (r7:eval x environment)) (read-source-file source-file #f))
    (set! source-file saved)))
