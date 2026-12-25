;;; Queries in the manner of SQL over tables, which are lists of records: a query is a list, it is compiled to closures.
;;;   (select (column ...) (from table) (join table column column) (where test) (group-by column ...) (having test)
;;;           (order-by (column up) ...) (limit n))

(import (scheme base) (scheme char) (scheme cxr) (scheme write) (srfi 1) (srfi 69) (srfi 132))

;;; ---- Tables: a row is a record of the program, the table knows the fields' names and accessors

(define-record-type table (make-relation name fields rows) relation? (name table-name) (fields table-fields) (rows table-rows set-table-rows!))

(define-record-type customer (make-customer id name city since) customer?
  (id customer-id) (name customer-name) (city customer-city) (since customer-since))
(define-record-type product (make-product id title kind price) product?
  (id product-id) (title product-title) (kind product-kind) (price product-price))
(define-record-type sale (make-sale id customer product count day discount) sale?
  (id sale-id) (customer sale-customer) (product sale-product) (count sale-count) (day sale-day) (discount sale-discount))

(define customers
  (make-relation 'customers `((customer-id . ,customer-id) (name . ,customer-name) (city . ,customer-city) (since . ,customer-since)) '()))
(define products
  (make-relation 'products `((product-id . ,product-id) (title . ,product-title) (kind . ,product-kind) (price . ,product-price)) '()))
(define sales
  (make-relation 'sales `((sale-id . ,sale-id) (customer . ,sale-customer) (product . ,sale-product) (count . ,sale-count)
                       (day . ,sale-day) (discount . ,sale-discount))
              '()))

(define tables (list customers products sales))

(define-record-type query-error (make-query-error message about) query-error?
  (message query-error-message) (about query-error-about))

(define (complain message about) (raise (make-query-error message about)))

(define (find-table name)
  (or (find (lambda (table) (eq? (table-name table) name)) tables)
      (complain "no such table" name)))

;;; ---- Expressions. While a query runs, a row is a list of records, one for each table that takes part; an environment
;;; is an association list from the column to a procedure that takes the row.

(define (table-environment table position)
  (map (lambda (field)
         (let ((get (cdr field)))
           (cons (car field)
                 (case position
                   ((0) (lambda (row) (get (car row))))
                   ((1) (lambda (row) (get (cadr row))))
                   (else (lambda (row) (get (list-ref row position))))))))
       (table-fields table)))

(define (like? text pattern)                    ; % stands for any characters, _ for one
  (let match ((s (string->list (string-downcase text))) (p (string->list (string-downcase pattern))))
    (cond ((null? p) (null? s))
          ((char=? (car p) #\%) (or (match s (cdr p)) (and (pair? s) (match (cdr s) p))))
          ((null? s) #f)
          ((or (char=? (car p) #\_) (char=? (car p) (car s))) (match (cdr s) (cdr p)))
          (else #f))))

(define functions
  `((+ . ,+) (- . ,-) (* . ,*) (/ . ,/) (< . ,<) (> . ,>) (<= . ,<=) (>= . ,>=) (= . ,equal?)
    (like . ,like?) (length . ,string-length) (upper . ,string-upcase) (quotient . ,quotient)))

(define (compile-expression x env)
  (cond
   ((symbol? x)
    (cond ((assq x env) => cdr)
          (else (complain "no such column" x))))
   ((not (pair? x)) (lambda (row) x))
   ((eq? (car x) 'quote) (let ((value (cadr x))) (lambda (row) value)))
   (else
    (let ((arguments (map (lambda (a) (compile-expression a env)) (cdr x))))
      (case (car x)
        ((and) (lambda (row) (every (lambda (f) (f row)) arguments)))
        ((or) (lambda (row) (any (lambda (f) (f row)) arguments)))
        ((not) (let ((f (car arguments))) (lambda (row) (not (f row)))))
        ((in) (let ((f (car arguments)) (values (cddr x))) (lambda (row) (and (member (f row) values) #t))))
        (else
         (let ((function (cond ((assq (car x) functions) => cdr) (else (complain "no such function" (car x))))))
           (if (= (length arguments) 2)
               (let ((f (car arguments)) (g (cadr arguments))) (lambda (row) (function (f row) (g row))))
               (lambda (row) (apply function (map (lambda (f) (f row)) arguments)))))))))))

;;; ---- Groups: (sum e), (average e), (count), (min e), (max e) take the list of rows of a group

(define aggregates '(sum average count min max))

(define (aggregate? x) (and (pair? x) (memq (car x) aggregates) #t))

(define (compile-aggregate x env)
  (let ((f (if (pair? (cdr x)) (compile-expression (cadr x) env) (lambda (row) 1))))
    (define (total rows) (fold (lambda (row sum) (+ sum (f row))) 0 rows))
    (case (car x)
      ((sum) total)
      ((count) length)
      ((average) (lambda (rows) (/ (total rows) (length rows))))
      ((min) (lambda (rows) (reduce min 0 (map f rows))))
      (else (lambda (rows) (reduce max 0 (map f rows)))))))

;; In a query with groups a column takes the group; one that is not an aggregate has the same value in all its rows.
(define (compile-grouped x env)
  (cond ((aggregate? x) (compile-aggregate x env))
        ((and (pair? x) (any (lambda (part) (or (pair? part) (symbol? part))) (cdr x)) (assq (car x) functions))
         => (lambda (entry)
              (let ((arguments (map (lambda (a) (compile-grouped a env)) (cdr x))))
                (lambda (rows) (apply (cdr entry) (map (lambda (f) (f rows)) arguments))))))
        (else (let ((f (compile-expression x env))) (lambda (rows) (f (car rows)))))))

(define (group-rows rows keys)
  (let ((groups (make-hash-table equal?)))
    (for-each (lambda (row)
                (hash-table-update!/default groups (map (lambda (key) (key row)) keys) (lambda (group) (cons row group)) '()))
              rows)
    (hash-table-values groups)))

;;; ---- Queries

(define (clause query name) (assq name (cddr query)))

(define (join-rows rows table left right env)
  (let ((index (make-hash-table equal?))
        (left (compile-expression left env))
        (right (cdr (or (assq right (table-fields table)) (complain "no such column" right)))))
    (for-each (lambda (record) (hash-table-update!/default index (right record) (lambda (l) (cons record l)) '()))
              (table-rows table))
    (append-map (lambda (row)
                  (map (lambda (record) (append row (list record)))
                       (hash-table-ref/default index (left row) '())))
                rows)))

(define (value<? a b)
  (cond ((and (number? a) (number? b)) (< a b))
        ((and (string? a) (string? b)) (string<? a b))
        (else (complain "cannot be ordered" a))))

;; orders: ((f . up?) ...)
(define (row<? orders)
  (lambda (a b)
    (let loop ((orders orders))
      (and (pair? orders)
           (let* ((f (car (car orders))) (x (f a)) (y (f b)))
             (cond ((value<? x y) (cdr (car orders)))
                   ((value<? y x) (not (cdr (car orders))))
                   (else (loop (cdr orders)))))))))

(define (run-query query)
  (let ((from (find-table (cadr (clause query 'from)))))
    (let loop ((clauses (cddr query))
               (rows (map list (table-rows from)))
               (env (table-environment from 0))
               (joined 1))
      (cond
       ((null? clauses) (finish-query query rows env))
       ((eq? (car (car clauses)) 'join)
        (let* ((join (cdr (car clauses))) (table (find-table (car join))))
          (loop (cdr clauses)
                (join-rows rows table (cadr join) (caddr join) env)
                (append env (table-environment table joined))
                (+ joined 1))))
       ((eq? (car (car clauses)) 'where)
        (loop (cdr clauses) (filter (compile-expression (cadr (car clauses)) env) rows) env joined))
       (else (loop (cdr clauses) rows env joined))))))

(define (finish-query query rows env)
  (let* ((columns (cadr query))
         (grouped? (or (clause query 'group-by) (any aggregate? columns)))
         (compile (lambda (x) (if grouped? (compile-grouped x env) (compile-expression x env))))
         (rows (cond ((clause query 'group-by)
                      => (lambda (c) (group-rows rows (map (lambda (x) (compile-expression x env)) (cdr c)))))
                     (grouped? (list rows))
                     (else rows)))
         (rows (cond ((clause query 'having) => (lambda (c) (filter (compile (cadr c)) rows)))
                     (else rows)))
         (rows (cond ((clause query 'order-by)
                      => (lambda (c)
                           (list-sort (row<? (map (lambda (o) (cons (compile (car o)) (eq? (cadr o) 'up))) (cdr c))) rows)))
                     (else rows)))
         (rows (cond ((clause query 'limit) => (lambda (c) (take rows (min (cadr c) (length rows)))))
                     (else rows)))
         (getters (map compile columns)))
    (map (lambda (row) (map (lambda (get) (get row)) getters)) rows)))

;;; ---- Output

(define (value->string v)
  (cond ((string? v) v)
        ((symbol? v) (symbol->string v))
        ((and (number? v) (exact-integer? v)) (number->string v))
        ((number? v)
         (let* ((cents (exact (round (* 100 v)))) (rest (remainder cents 100)))
           (string-append (number->string (quotient cents 100)) (if (< rest 10) ".0" ".") (number->string rest))))
        (else (if v "yes" "no"))))

(define (pad s width) (string-append s (make-string (max 0 (- width (string-length s))) #\space)))

(define (print-result rows)
  (let* ((cells (map (lambda (row) (map value->string row)) rows))
         (widths (if (null? cells) '() (apply map max (map (lambda (row) (map string-length row)) cells)))))
    (for-each (lambda (row)
                (for-each (lambda (cell width) (display "  ") (display (pad cell width))) row widths)
                (newline))
              cells)))

(define (try query)
  (guard (e ((query-error? e)
             (display "  error: ") (display (query-error-message e)) (display " ") (display (query-error-about e)) (newline)))
    (print-result (run-query query))))

;;; ---- Data

(define seed 65537)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define (pick v) (vector-ref v (random (vector-length v))))

(define (random-name)
  (let* ((a (pick '#("An" "Bo" "Cla" "Do" "El" "Fre" "Gui" "Ha"))) (b (pick '#("na" "ris" "ra" "ri" "sa" "do" "lem" "nk")))
         (c (pick '#("Smith" "Tremblay" "Meyer" "Rossi" "Sato" "Novak" "Silva" "Olsen"))))
    (string-append a b " " c)))

(define (generate n make)
  (let loop ((i 1) (rows '()))
    (if (> i n) (reverse rows) (loop (+ i 1) (cons (make i) rows)))))

(define (fill-tables! scale)
  (set-table-rows! customers
                   (generate (* 20 scale)
                             (lambda (i)
                               (let* ((name (random-name)) (city (pick '#("Oslo" "Paris" "Lima" "Kyoto" "Quito")))
                                      (since (+ 1990 (random 35))))
                                 (make-customer i name city since)))))
  (set-table-rows! products
                   (generate (* 5 scale)
                             (lambda (i)
                               (let* ((kind (pick '#(tool toy book food))) (price (/ (+ 50 (random 10000)) 100)))
                                 (make-product i (string-append "No. " (number->string i)) kind price)))))
  (set-table-rows! sales
                   (generate (* 300 scale)
                             (lambda (i)
                               (let* ((customer (+ 1 (random (* 20 scale)))) (product (+ 1 (random (* 5 scale))))
                                      (count (+ 1 (random 9))) (day (random 365)) (discount (/ (random 4) 16.)))
                                 (make-sale i customer product count day discount))))))

(define queries
  '((select (name city since) (from customers) (where (and (like name "%ris s%") (< since 1995))) (order-by (since up) (name up) (city up)) (limit 6))
    (select (city (count) (min since) (max since)) (from customers) (group-by city) (order-by ((count) down) (city up)))
    (select (kind (sum count) (sum (* count price)) (average (- 1 discount)))
            (from sales) (join products product product-id)
            (group-by kind) (order-by ((sum count) down)))
    (select (city kind (sum (* (* count price) (- 1 discount))))
            (from sales) (join customers customer customer-id) (join products product product-id)
            (where (and (in city "Oslo" "Lima") (not (= kind 'food)) (> count 3)))
            (group-by city kind)
            (order-by (city up) ((sum count) down)))
    (select (name customer-id (count) (sum (* count price)))
            (from sales) (join customers customer customer-id) (join products product product-id)
            (group-by customer-id) (having (> (count) 20))
            (order-by ((sum (* count price)) down) (customer-id up)) (limit 5))
    (select ((quotient day 91) (count) (average count)) (from sales) (where (> discount 0)) (group-by (quotient day 91))
            (order-by ((quotient day 91) up)))
    (select (sale-id day count) (from sales) (where (= count 9)) (order-by (day down) (sale-id up)) (limit 4))
    (select ((count)) (from sales) (join customers customer customer-id) (where (like name "%a%o%")))
    (select (name) (from customers) (where (= colour 3)))
    (select (name) (from suppliers))))

(define (main scale rounds)
  (fill-tables! scale)
  (for-each (lambda (query) (display (car (cadr query))) (newline) (try query)) queries)
  (do ((k 1 (+ k 1))) ((= k rounds))
    (for-each run-query (take queries 8))))

(main 60 14)
