;; The compiler as a program.
;;
;;     tower program.scm -o program.c [--library dir/] [--ir] [--source]
;;     tower --repl [file.scm]

(include "../lib/all.scm")
(include "../lib/eval.scm")
(include "prims.scm")
(include "expand.scm")
(include "host.scm")
(include "optimize.scm")
(include "lower.scm")
(include "improve.scm")
(include "ir-check.scm")
(include "live.scm")
(include "image.scm")
(include "backend-c.scm")
(include "host-c.scm")
(include "compile.scm")
(include "repl.scm")

;; The library's macros are part of the compiler. This macro turns each
;; (define-macro (name . params) body ...) of a file into code that registers
;; the macro when the compiler starts, as an already compiled procedure.
(define-macro (builtin-macros . paths)
  (cons 'begin
        (append-map
         (lambda (path)
           (map (lambda (form)
                  `(register-macro! ',(caadr form) (lambda ,(cdadr form) . ,(cddr form))))
                (filter (lambda (form) (if (pair? form) (eq? (car form) 'define-macro) #f))
                        (read-from-string (read-file path)))))
         paths)))
(builtin-macros "lib/macros.scm" "lib/dynamic.scm")

(export-library)
(hide-program)

(define (usage)
  (write-string "usage: tower program.scm [-o program.c] [--library dir/] [--ir] [--source]\n" stderr)
  (exit 64))

;; Mistakes in the program get a message; only our own mistakes get a backtrace.
(define (compile path)
  (let ((program
         (with-handler
          (lambda (c)
            (if (and (condition? c) (memq (condition-kind c) '(error read)))
                (begin (write-string (string-append "error: " (condition->string c) "\n") stderr)
                       (exit 65))
                (raise c)))
          (lambda () (compile-file path)))))
    (check-program program)
    program))

(define (main arguments)
  (let loop ((l arguments) (input #f) (output #f) (ir? #f))
    (cond ((null? l)
           (if (not input) (usage))
           (let* ((program (compile input))
                  (port (if output (open-output-file output) stdout)))
             (if ir?
                 (for-each (lambda (p) (write (ir->datum p) port) (newline port)) (cddr program))
                 (generate-c program port))
             (close-output-port port)))
          ((and (string=? (car l) "-o") (pair? (cdr l))) (loop (cddr l) input (cadr l) ir?))
          ((and (string=? (car l) "--library") (pair? (cdr l)))
           (set! library-directory (cadr l)) (loop (cddr l) input output ir?))
          ((string=? (car l) "--repl")
           (set! source-file "typed")
           (set! interactive? #t)
           (for-each load-file (cdr l))
           (repl))
          ((string=? (car l) "--ir") (loop (cdr l) input output #t))
          ((string=? (car l) "--source") (set! include-source? #t) (loop (cdr l) input output ir?))
          (else (loop (cdr l) (car l) output ir?)))))

;; Output must not depend on what the system running us has already generated.
(set! %gensym-count 0)

(main (command-line))
