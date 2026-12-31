;; same.scm -- run by real Gambit and by our stand-in: evaluates the questions of a file and prints an answer for each.
;; A question is an expression; or (each (f ...) (argument ...) ...): each of these procedures with each choice of arguments.
(define same#number 0)
(define same#first 0)                     ; answers before this one are there already: a crash has ended the run after them
(define same#answer
  (lambda (x)
    (set! same#number (+ same#number 1))
    (if (>= same#number same#first)
        (begin
          (display same#number) (display " ") (display (call-with-output-string (lambda (p) (write x p)))) (display " => ") (force-output)
          (display (same#result x)) (newline))
        (if (and (pair? x) (memq (car x) '(define define-structure))) (same#result x)))))
(define same#result
  (lambda (x)
    (call-with-output-string
      (lambda (p)
        (with-exception-catcher
          (lambda (e) (display "exception: " p) (display-exception e p))
          (lambda () (let ((v (eval x))) (if (##values? v) (begin (display "values " p) (write (##values->list v) p)) (write v p)))))))))
(define same#each
  (lambda (f lists arguments)
    (if (null? lists) (same#answer (cons f (reverse arguments)))
        (for-each (lambda (a) (same#each f (cdr lists) (cons a arguments))) (car lists)))))
(define same#main
  (lambda (file first)
    (set! same#first (string->number first))
    (call-with-input-file file
      (lambda (port)
        (let loop ((x (read port)))
          (if (eof-object? x) (force-output)
              (begin
                (if (and (pair? x) (eq? (car x) 'each)) (for-each (lambda (f) (same#each f (cddr x) '())) (cadr x)) (same#answer x))
                (loop (read port)))))))))
