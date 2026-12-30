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
  (let ((module (%environment sets))) (set-module-fixed?! module #t) module))
(define (%environment sets)
  (set! %environments (+ %environments 1))
  (let ((module (new-module (string-append "environment" (number->string %environments) ":"))))
    (%expanding (lambda () (at-phase 0 (lambda () (import! sets module)))))
    module))

;; What the program consists of: src/r7rs-compile.scm calls this before anything of it runs. libraries: see `included-libraries' in
;; src/r7rs.scm; variables and contents: the same for the program itself; constants: the globals that it never assigns.
(define %program #f)
(define %constants #f)                   ; a list, until it is needed as a table
(define (%note-program! libraries variables constants contents)
  (set! %program (cons variables contents))
  (for-each (lambda (l) (table-set! included-libraries (car l) (cdr l))) libraries)
  (set! %constants constants)
  (set! constant-of-program?
    (lambda (g)
      (if (not (table? %constants)) (let ((all (make-table))) (for-each (lambda (g) (table-set! all g #t)) %constants) (set! %constants all)))
      (table-ref %constants g #f)))
  (set! variable-to-define %own-variable))

;; (eval '(define x 3) (interaction-environment)), where the compiled program defines x and never assigns it. The compiler has relied on that: the value may be
;; written into the code, procedures inlined, types known from it. So the program's x cannot change any more. But R7RS (6.12) calls this environment mutable,
;; and a definition has to work. What we do is what a definition of an imported name does, `car' for example: from then on the name means a new variable, here.
;; It starts with the value of the old one, so that (define x (+ x 1)) is what one expects. All that `eval' and `load' see later uses the new one; what is compiled, and what
;; `eval' has made before, goes on with the old one. A variable that the program does assign is shared, and a definition is an assignment that both see.
;; An assignment without a definition remains an error, as for imported names: the program would not see it, and nobody would be told.
(define (%own-variable g)
  (if (not (constant-of-program? g)) g
      (let ((new (symbol-append g "~eval")))
        (run-item (list 'define new (list 'global g)))
        new)))

;; The top level of the program: the standard libraries, what it imports, and what it defines.
(define %interaction-environment #f)
(define (r7:interaction-environment)
  (if (not %interaction-environment)
      (let ((module (new-module "main:")))
        (%expanding
         (lambda ()
           (at-phase 0 (lambda () (import! (map car r7rs-libraries) module)))
           (if %program (set-contents! module (car %program) (%read-literal (cdr %program))))))
        (set! %interaction-environment module)))
  %interaction-environment)

;; R7RS leaves open what a definition does in these two. Old programs make some, so they can.
(define (r7:scheme-report-environment version) (%environment '((scheme r5rs))))
(define (r7:null-environment version)
  (%environment '((only (scheme r5rs) ... => _ and begin case cond define define-syntax delay do else if lambda let let*
                    let-syntax letrec letrec-syntax or quasiquote quote set! syntax-rules unquote unquote-splicing))))

;; --lazy-eval: the program's own variables are not there for eval. To ask for one is an error that says so, and also to define one: the program
;; would not see it.
(define %hidden '())
(define (%note-hidden! names) (set! %hidden names))
(define (%program-name g)                  ; main:x names x
  (let* ((s (symbol->string g)) (n (string-length s)))
    (if (and (> n 5) (string=? (substring s 0 5) "main:")) (string->symbol (substring s 5 n)) g)))
(define (%check-hidden items)
  (let walk ((x items))
    (cond ((not (pair? x)) #f)
          ((eq? (car x) 'quote) #f)
          ((and (memq (car x) '(global set-global! define)) (pair? (cdr x)) (symbol? (cadr x)) (memq (%program-name (cadr x)) %hidden))
           (r7:error "eval does not see the program's own variables (built with --lazy-eval); this is one:" (%program-name (cadr x))))
          (else (walk (car x)) (walk (cdr x))))))

;; Importing a library may have loaded it: run its body first.
(define (r7:eval x environment)
  (if (not (module? environment)) (%wrong 'eval "not an environment" environment))
  (let ((items (%expanding (lambda () (expand-with-libraries (list x) environment)))))
    (if (eq? environment %interaction-environment) (%check-hidden items))
    (fold-left (lambda (result item) (run-item item)) (void) items)))

(define (r7:load path . environment)
  (let ((environment (if (pair? environment) (car environment) (r7:interaction-environment)))
        (saved source-file))
    (set! source-file (%utf8 path 'load))
    (for-each (lambda (x) (r7:eval x environment)) (read-source-file source-file #f))
    (set! source-file saved)))
