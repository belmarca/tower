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
    (%expanding (lambda () (at-phase 0 (lambda () (import! sets module)))))
    module))

;; What the program consists of: src/r7rs-compile.scm calls this before anything of it runs. Texts are only read when they are needed.
;; libraries: ((name . text) ...); variables: those visible at its top level, without "main:"; constants: globals that it never assigns.
(define %program #f)
(define %constants #f)                   ; a list, until it is needed as a table
(define (%note-program! libraries variables constants imports macros)
  (set! %program (list imports variables macros))
  (set! %constants constants)
  (set! constant-of-program?
    (lambda (g)
      (if (not (table? %constants)) (let ((all (make-table))) (for-each (lambda (g) (table-set! all g #t)) %constants) (set! %constants all)))
      (table-ref %constants g #f)))
  (for-each (lambda (l) (table-set! included-libraries (car l) (cdr l))) libraries))

;; The top level of the program: the standard libraries, what it imports, and what it defines.
(define %interaction-environment #f)
(define (r7:interaction-environment)
  (if (not %interaction-environment)
      (let ((module (new-module "main:")))
        (define (import-all! sets) (%expanding (lambda () (at-phase 0 (lambda () (import! sets module))))))
        (import-all! (map car r7rs-libraries))
        (when %program
          (import-all! (%read-literal (car %program)))
          (%expanding
           (lambda ()
             (at-phase 0 (lambda ()
                           (for-each (lambda (x) (bind-identifier! x (module-scopes module) (cons 'global (symbol-append "main:" x))))
                                     (cadr %program))))
             (expand-program (%read-literal (caddr %program)) module))))
        (set! %interaction-environment module)))
  %interaction-environment)

(define (r7:scheme-report-environment version) (r7:environment '(scheme r5rs)))
(define (r7:null-environment version)
  (r7:environment '(only (scheme r5rs) ... => _ and begin case cond define define-syntax delay do else if lambda let let*
                    let-syntax letrec letrec-syntax or quasiquote quote set! syntax-rules unquote unquote-splicing)))

;; Importing a library may have loaded it: run its body first.
(define (r7:eval x environment)
  (if (not (module? environment)) (%wrong 'eval "not an environment" environment))
  (let ((items (%expanding (lambda ()
                             (let ((items (expand-with-libraries (list x) environment)))
                               (for-each (lambda (item)
                                           (if (and (eq? (car item) 'define) (constant-of-program? (cadr item)))
                                               (r7rs-error "cannot define again a variable that the compiled program never assigns:" x)))
                                         items)
                               items)))))
    (fold-left (lambda (result item) (run-item item)) (void) items)))

(define (r7:load path . environment)
  (let ((environment (if (pair? environment) (car environment) (r7:interaction-environment)))
        (saved source-file))
    (set! source-file (%utf8 path 'load))
    (for-each (lambda (x) (r7:eval x environment)) (read-source-file source-file #f))
    (set! source-file saved)))
