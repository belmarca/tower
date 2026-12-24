;; Write 200000 lines with names, numbers in columns and a list. Output to /dev/null.
(include "../format.scm")
(define (lines n line) (let loop ((i 0)) (if (< i n) (begin (line "item" i '((1) (22) (333))) (loop (+ i 1))))))

;;; interpreted
(define parts (read-format (string-append "~a ~8d: (~{ ~4d~}), done" "~%")))
(lines 200000 (lambda (name i l) (run-format parts name i l)))

;;; specialized
(lines 200000 (lambda (name i l) (format "~a ~8d: (~{ ~4d~}), done~%" name i l)))

;;; by hand
(define (padded n width)
  (let ((s (number->string n)))
    (let loop ((n (string-length s))) (if (< n width) (begin (write-string " ") (loop (+ n 1)))))
    (write-string s)))
(lines 200000 (lambda (name i l)
                (display name) (write-string " ") (padded i 8) (write-string ": (")
                (for-each (lambda (x) (write-string " ") (padded (car x) 4)) l)
                (write-string "), done\n")))
