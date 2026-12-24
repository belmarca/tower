;; Mean of the numbers in each row; one row has a mistake.
(define-record row name numbers)

(define (sum l) (if (null? l) 0 (+ (car l) (sum (cdr l)))))
(define (mean row) (quotient (sum (row-numbers row)) (length (row-numbers row))))
(define rows (list (make-row 'a '(1 2 3)) (make-row 'b '(4 five 6)) (make-row 'c '(7 8 9))))
(define (report row) (print (row-name row) ": " (mean row)))

(for-each report rows)
(print "total: " (+ 1 (error "how much?" 'really)))
