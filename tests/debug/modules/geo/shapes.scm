(export area make-square total)
(use "../util.scm")
(define-record square side)
(define (side s) (square-side s))
(define (area s)
  (let ((n (side s)))
    (* n
       n)))
(define (total l)
  (let loop ((l l) (sum 0))
    (if (null? l)
        sum
        (loop (cdr l)
              (add sum (area (car l)))))))
