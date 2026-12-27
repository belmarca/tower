
;;;; The names that a program has from the start: in Gambit, `if' is a macro for ##if. See ##interaction-cte in lib/_eval.scm. A few
;;;; forms that its runtime system defines are here as macros of our own.
(define (host:alias name)
  (lambda (s) (let ((at (source-locat s))) (make-source (cons (make-source name at) (cdr (source-code s))) at))))
(define (host:macro expand)              ; from datum to datum: the parts keep their places
  (lambda (s) (sourcify-deep (apply expand (cdr (source-code s))) s)))
(define (host:syntax expander) (**make-macro-descr #t -1 expander #f))
(define host:macros
  (append
    (map (lambda (name) (cons name (host:syntax (host:alias (string->symbol (string-append "##" (symbol->string name)))))))
         '(lambda quote let define quasiquote set! if cond and or case let* letrec letrec* let-values let*-values letrec-values
           letrec*-values do guard delay future c-define-type c-declare c-initialize c-lambda c-define begin define-macro include declare
           namespace this-source-file define-syntax))
    (map (lambda (m) (cons (car m) (host:syntax (host:macro (cdr m)))))
         (list (cons 'when (lambda (test . body) `(|##if| ,test (|##begin| ,@body))))
               (cons 'unless (lambda (test . body) `(|##if| ,test (|##void|) (|##begin| ,@body))))
               (cons 'cond-expand
                     (lambda clauses
                       (let loop ((l (map source-code clauses)))
                         (cond ((null? l) '(|##begin|))
                               ((memq (source-code (caar l)) '(else gambit)) (cons '|##begin| (cdar l)))
                               (else (loop (cdr l)))))))))))
(set! make-global-environment
  (lambda ()
    (let loop ((env (env-frame #f '())) (l host:macros))
      (if (null? l) env (loop (env-macro env (caar l) (cdar l)) (cdr l))))))

;;;; What _gsclib.scm does for `gsc -c -o output.c input.scm'
(let* ((input (cadr (command-line))) (output (caddr (command-line)))
       (name (path-strip-directory (path-strip-extension output))))
  (if (not (compile-program input
                            (list (list 'target 'C) (list 'linker-name name) (list 'module-ref (string->symbol name)))
                            (lambda () output) #f))
      (exit 1)))
