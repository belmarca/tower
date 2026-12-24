;; Count the solutions of the n queens problem. The queens placed so far are a
;; list of row numbers, most recent column first.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

;; Can a queen go in `row`, `distance` columns to the right of the first of `placed`?
(define (safe? row distance placed)
  (or (null? placed)
      (let ((other (car placed)))
        (and (not (= other row))
             (not (= other (+ row distance)))
             (not (= other (- row distance)))
             (safe? row (+ distance 1) (cdr placed))))))

(define (count-solutions n column placed)
  (if (= column n)
      1
      (let loop ((row 0) (total 0))
        (cond ((= row n) total)
              ((safe? row 1 placed)
               (loop (+ row 1)
                     (+ total (count-solutions n (+ column 1) (cons row placed)))))
              (else (loop (+ row 1) total))))))

(display (count-solutions (size-argument 13) 0 '()))
(newline)
