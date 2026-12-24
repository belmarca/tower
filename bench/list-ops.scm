;; Higher order functions on long lists: build, map, filter, reverse and fold
;; a list of n fixnums, ten times over. `map` and `reverse` are the library's.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define (count-up from n)
  (let loop ((i (- n 1)) (l '()))
    (if (< i 0) l (loop (- i 1) (cons (+ from i) l)))))

(define (keep-matching keep? l)
  (cond ((null? l) '())
        ((keep? (car l)) (cons (car l) (keep-matching keep? (cdr l))))
        (else (keep-matching keep? (cdr l)))))

(define (fold-list f acc l)
  (if (null? l)
      acc
      (fold-list f (f acc (car l)) (cdr l))))

(define (one-round from n)
  (let* ((numbers (count-up from n))
         (tripled (map (lambda (x) (+ (* 3 x) from)) numbers))
         (kept (keep-matching (lambda (x) (= (bitwise-and x 3) 1)) tripled))
         (reversed (reverse kept)))
    (fold-list (lambda (acc x) (remainder (+ (* acc 31) x) 1000003)) 0 reversed)))

(define (main n)
  (do ((round 0 (+ round 1))
       (sum 0 (+ sum (one-round round n))))
      ((= round 10) (display sum) (newline))))

(main (size-argument 1000000))
