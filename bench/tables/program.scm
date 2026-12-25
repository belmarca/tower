;;; Three programs that spend most of their time in hash tables. The keys are strings, symbols, and lists.
;;; Each prints its result, the same in every system, and its seconds. An argument n makes them do their work n times.

;; The "minimal standard" generator of Park and Miller.
(define (next-random x) (remainder (* x 16807) 2147483647))

;; Words have two to six letters. Their numbers are products of two random numbers, so that some are much more
;; frequent than others.
(define (word k)
  (let loop ((k k) (letters '()))
    (if (and (= k 0) (pair? letters) (pair? (cdr letters)))
        (list->string letters)
        (loop (quotient k 26) (cons (integer->char (+ 97 (remainder k 26))) letters)))))
(define (make-words n)
  (let ((words (make-vector n "")))
    (let loop ((i 0) (x 42))
      (if (< i n)
          (let* ((y (next-random x)) (z (next-random y)))
            (vector-set! words i (word (* (remainder y 400) (remainder z 400))))
            (loop (+ i 1) z))))
    words))

;; ---- Strings: how often is each word there? Then forget those that are there an odd number of times.

(define (count-words words)
  (let ((table (make-hash-table string=?)) (n (vector-length words)) (highest 0) (sum 0))
    (do ((i 0 (+ i 1))) ((= i n))
      (hash-table-update!/default table (vector-ref words i) (lambda (count) (+ count 1)) 0))
    (let ((different (hash-table-size table)))
      (do ((i 0 (+ i 1))) ((= i n))
        (if (odd? (hash-table-ref/default table (vector-ref words i) 0)) (hash-table-delete! table (vector-ref words i))))
      (hash-table-walk table (lambda (word count) (set! highest (max highest count)) (set! sum (+ sum count))))
      (list different (hash-table-size table) highest sum))))

;; ---- Symbols: which modules does one need, directly or not? Two tables: what each imports, and what we have seen.
;; We follow chains of at most 1000 imports, so that no system needs a deep stack.

(define (make-modules words)
  (let ((imports (make-hash-table eq?)) (n (vector-length words)))
    (do ((i 0 (+ i 1))) ((= i n) imports)
      (let ((name (vector-ref words i)))
        (hash-table-set! imports name
                         (cons (vector-ref words (remainder (* i 7919) n)) (hash-table-ref/default imports name '())))))))
(define (needed imports start)
  (let ((seen (make-hash-table eq?)))
    (let visit ((name start) (depth 1))
      (if (and (< depth 1000) (not (hash-table-ref/default seen name #f)))
          (begin
            (hash-table-set! seen name depth)
            (for-each (lambda (x) (visit x (+ depth 1))) (hash-table-ref/default imports name '())))))
    (hash-table-size seen)))

;; ---- equal?: all positions of the puzzle with eight tiles in a square of nine, a list of nine numbers, by their
;; distance from the first. 0 is the free place.

(define (swapped position i j)          ; i < j
  (let ((a (list-ref position i)) (b (list-ref position j)))
    (let loop ((l position) (k 0))
      (cond ((null? l) '())
            ((= k i) (cons b (loop (cdr l) (+ k 1))))
            ((= k j) (cons a (cdr l)))
            (else (cons (car l) (loop (cdr l) (+ k 1))))))))
(define (place-of-free position) (let loop ((l position) (i 0)) (if (= (car l) 0) i (loop (cdr l) (+ i 1)))))
(define (count-positions start)
  (let ((distances (make-hash-table equal?)))
    (define (visit positions distance)  ; those among positions that are new, and their neighbours after them
      (let loop ((l positions) (next '()))
        (if (null? l)
            (if (null? next) (list (hash-table-size distances) (- distance 1)) (visit next (+ distance 1)))
            (let ((p (car l)))
              (if (hash-table-ref/default distances p #f)
                  (loop (cdr l) next)
                  (let* ((free (place-of-free p)) (column (remainder free 3)))
                    (hash-table-set! distances p distance)
                    (let* ((next (if (> free 2) (cons (swapped p (- free 3) free) next) next))
                           (next (if (< free 6) (cons (swapped p free (+ free 3)) next) next))
                           (next (if (> column 0) (cons (swapped p (- free 1) free) next) next)))
                      (loop (cdr l) (if (< column 2) (cons (swapped p free (+ free 1)) next) next)))))))))
    (visit (list start) 0)))

;; ----

(define (repeat times f) (let ((result (f))) (if (> times 1) (repeat (- times 1) f) result)))
(define (report name f)
  (let* ((start (current-jiffy)) (result (f)) (end (current-jiffy)))
    (for-each display
              (list name ": " result "  " (/ (round (* 1000. (/ (- end start) (jiffies-per-second)))) 1000.) " s"))
    (newline)))

(let* ((arguments (cdr (command-line))) (times (if (pair? arguments) (string->number (car arguments)) 1))
       (words (make-words 1000000)) (names (vector-map string->symbol words)))
  (report "strings" (lambda () (repeat times (lambda () (count-words words)))))
  (report "symbols" (lambda () (repeat times (lambda () (needed (make-modules names) (vector-ref names 0))))))
  (report "lists" (lambda () (repeat times (lambda () (count-positions '(1 2 3 4 5 6 7 8 0)))))))
