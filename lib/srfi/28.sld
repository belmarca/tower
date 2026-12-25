;;; SRFI 28: format, with ~a ~s ~% ~~. Values that are left over are an error too.

(define-library (srfi 28)
  (export format)
  (import (scheme base) (scheme write))
  (begin
    (define (format template . values)
      (let ((port (open-output-string)) (n (string-length template)))
        (define (fail message) (error (string-append "format: " message) template))
        (define (value l) (if (null? l) (fail "too few values for:") (car l)))
        (let loop ((i 0) (l values))
          (cond ((= i n) (if (pair? l) (fail "too many values for:")) (get-output-string port))
                ((not (char=? (string-ref template i) #\~)) (write-char (string-ref template i) port) (loop (+ i 1) l))
                ((= (+ i 1) n) (fail "a ~ at the end of:"))
                (else
                 (case (string-ref template (+ i 1))
                   ((#\a) (display (value l) port) (loop (+ i 2) (cdr l)))
                   ((#\s) (write (value l) port) (loop (+ i 2) (cdr l)))
                   ((#\%) (newline port) (loop (+ i 2) l))
                   ((#\~) (write-char #\~ port) (loop (+ i 2) l))
                   (else (fail "after a ~ there is neither a, s, % nor ~ in:"))))))))))
