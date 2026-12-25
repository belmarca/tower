;; Read all data of a file. For each, two lines: as `write' and as `display' show it, with line ends as ~. Everything goes to
;; a file and to a string, which must be the same; and what was written reads back as the same.
(import (scheme base) (scheme file) (scheme read) (scheme write) (scheme process-context))

(define (to-string f) (let ((p (open-output-string))) (f p) (get-output-string p)))
(define (on-a-line s)
  (string-for-each (lambda (c) (write-char (if (char=? c #\newline) #\~ c))) s)
  (newline))

(define wrong 0)
(define (complain what x) (set! wrong (+ wrong 1)) (display what) (write x) (newline))
(define data (call-with-input-file (cadr (command-line)) (lambda (p) (let loop ((l '())) (let ((x (read p))) (if (eof-object? x) (reverse l) (loop (cons x l))))))))
(define copy (string-append (cadr (command-line)) ".written"))

(define written (map (lambda (x) (to-string (lambda (p) (write x p)))) data))
(define displayed (map (lambda (x) (to-string (lambda (p) (display x p)))) data))
(for-each
 (lambda (x w d)
   (on-a-line w)
   (on-a-line d)
   (if (not (string=? w (to-string (lambda (p) (write (read (open-input-string w)) p))))) (complain "does not read back: " x))
   (if (not (string=? w (to-string (lambda (p) (write-simple x p))))) (complain "write-simple differs: " x))
   (if (and (number? x) (not (string=? w (number->string x)))) (complain "number->string differs: " x))
   (if (and (string? x) (not (string=? d x (to-string (lambda (p) (write-string x p))) (to-string (lambda (p) (write-string x p 0 (string-length x))))))) (complain "write-string differs: " x)))
 data written displayed)

;; To a file, whose buffer is full again and again in the middle of something
(call-with-output-file copy (lambda (p) (for-each (lambda (x) (write x p) (display x p)) data)))
(define (contents path) (call-with-input-file path (lambda (p) (let loop ((l '())) (let ((s (read-string 3000 p))) (if (eof-object? s) (apply string-append (reverse l)) (loop (cons s l))))))))
(if (not (string=? (contents copy) (apply string-append (map string-append written displayed)))) (complain "a file has something else than a string: " copy))
(delete-file copy)
(exit (if (= wrong 0) 0 1))
