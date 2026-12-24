;; The command line of the compilers: src/main.scm and src/r7rs-main.scm.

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

;; compile: path -> IR
(define (main compile arguments)
  (let loop ((l arguments) (input #f) (output #f) (ir? #f))
    (cond ((null? l)
           (if (not input) (usage))
           (let ((program (compile input)) (port (if output (open-output-file output) stdout)))
             (if ir?
                 (for-each (lambda (p) (write (ir->datum p) port) (newline port)) (cddr program))
                 (generate-c program port))
             (close-output-port port)))
          ((and (string=? (car l) "-o") (pair? (cdr l))) (loop (cddr l) input (cadr l) ir?))
          ((and (string=? (car l) "--library") (pair? (cdr l)))
           (set! library-directory (cadr l)) (loop (cddr l) input output ir?))
          ((string=? (car l) "--ir") (loop (cdr l) input output #t))
          ((string=? (car l) "--source") (set! include-source? #t) (loop (cdr l) input output ir?))
          (else (loop (cdr l) (car l) output ir?)))))

;; Output must not depend on what the system running us has already generated.
(set! %gensym-count 0)
