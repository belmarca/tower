;; Read all data in each of the files given, from the file and from a string; show them so that no property of
;; `write' matters. A read error ends the file.
(import (scheme base) (scheme file) (scheme read) (scheme write) (scheme inexact) (scheme cxr) (scheme process-context))

(define (show-codes mark s)
  (display mark)
  (string-for-each (lambda (c) (display (char->integer c)) (display ".")) s))

(define (show x)
  (cond ((pair? x)
         (display "(")
         (let loop ((x x))
           (show (car x))
           (cond ((pair? (cdr x)) (display " ") (loop (cdr x)))
                 ((not (null? (cdr x))) (display " . ") (show (cdr x)))))
         (display ")"))
        ((string? x) (show-codes "s" x))
        ((symbol? x) (show-codes "y" (symbol->string x)))
        ((char? x) (display "c") (display (char->integer x)))
        ((vector? x) (display "#") (show (vector->list x)))
        ((bytevector? x) (display "b") (show (map (lambda (i) (bytevector-u8-ref x i)) (iota (bytevector-length x)))))
        ((and (number? x) (inexact? x))
         (cond ((nan? x) (display "nan"))
               ((infinite? x) (display (if (< x 0) "-inf" "inf")))
               ((and (= x 0) (< (/ 1. x) 0)) (display "f-0"))
               (else (display "f") (display (exact x)))))
        (else (write x))))              ; exact numbers, booleans, ()
(define (iota n) (let loop ((n n) (l '())) (if (= n 0) l (loop (- n 1) (cons (- n 1) l)))))

(define (read-all port)
  (guard (e ((read-error? e) (display "error: ") (display (error-object-message e)) (newline)))
    (let loop ()
      (let ((x (read port)))
        (if (not (eof-object? x)) (begin (show x) (newline) (loop)))))))

(define (contents path)
  (call-with-input-file path
    (lambda (port) (let loop ((l '())) (let ((s (read-string 5000 port))) (if (eof-object? s) (apply string-append (reverse l)) (loop (cons s l))))))))

(for-each
 (lambda (path)
   (call-with-input-file path read-all)
   (display "---") (newline)
   (read-all (open-input-string (contents path)))
   (display "===") (newline))
 (cdr (command-line)))
