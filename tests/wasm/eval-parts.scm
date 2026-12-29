;;; The second file of --eval-on-demand in two (--eval-record, --eval-profile, --eval-rest; docs/SIDE-MODULES.md). With the argument "record",
;;; a few typical evals, and the names of what they called. Else the argument is the directory of the program: the rest is there as
;;; "eval-parts.hold" and not yet under its name.
(import (scheme base) (scheme write) (scheme file) (scheme eval) (scheme repl) (scheme process-context) (only (tower core) symbol-value))

(define argument (cadr (command-line)))
(define (file name) (string-append argument "/" name))
(define (show x) (write x) (newline))
(define (ev x) (eval x (interaction-environment)))

(define (typical)
  (show (ev '(let loop ((i 0) (l '())) (if (< i 3) (loop (+ i 1) (cons i l)) l))))
  (ev '(define (square x) (* x x)))
  (show (ev '(square 7))))
;; what the recording did not see
(define (other)
  (guard (e ((error-object? e) (error-object-message e)))
    (ev '(begin (define-record-type box (make-box a) box? (a unbox)) (define-values (p q) (values 1 2))
                (let*-values (((r s) (values q p))) (list (unbox (make-box r)) s (string-upcase "abc")))))))

(if (string=? argument "record")
    (begin (typical)
           (for-each (lambda (name) (display name) (newline)) (symbol-value '%eval-ran)))
    (begin (typical)
           (show (other))               ; the rest is not there: an error that can be caught
           (call-with-port (open-binary-input-file (file "eval-parts.hold"))
             (lambda (in)
               (call-with-port (open-binary-output-file (file "eval-parts.eval.rest.wasm"))
                 (lambda (to)
                   (let loop () (let ((b (read-bytevector 65536 in))) (unless (eof-object? b) (write-bytevector b to) (loop))))))))
           (show (other))               ; and the next call fetches it
           (typical)))
