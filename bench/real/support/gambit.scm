;;; What stands in front of a program for Gambit, instead of its imports: the declarations are those of ecraven's
;;; r7rs-benchmarks; SRFI 69 on Gambit's own tables, SRFI 132 on its own list-sort.
(declare (standard-bindings) (extended-bindings) (block))

(define (make-hash-table test) (make-table test: test))
(define hash-table-missing (list 'missing))
(define (hash-table-ref table key otherwise)
  (let ((x (table-ref table key hash-table-missing))) (if (eq? x hash-table-missing) (otherwise) x)))
(define (hash-table-ref/default table key default) (table-ref table key default))
(define (hash-table-set! table key value) (table-set! table key value))
(define (hash-table-update!/default table key f default) (table-set! table key (f (table-ref table key default))))
(define (hash-table-size table) (table-length table))
(define (hash-table-values table) (map cdr (table->list table)))
(define (hash-table-walk table f) (table-for-each f table))

(define (vector-sort! less? v)
  (let loop ((l (list-sort less? (vector->list v))) (i 0))
    (when (pair? l) (vector-set! v i (car l)) (loop (cdr l) (+ i 1)))))

;; In Gambit 4.9.7-86 compiled code of the form (let-values (((a b) (f x))) ...) fails: "Operator is not a PROCEDURE"
;; (its interpreter is right, `receive' is right). So these three are made of `receive' here.
(define-macro (let-values bindings . body)
  (if (and (pair? bindings) (null? (cdr bindings)))
      `(receive ,(caar bindings) ,(cadar bindings) ,@body)
      (let ((renamed (map (lambda (b) (map (lambda (name) (cons name (gensym name))) (car b))) bindings)))
        (let loop ((bindings bindings) (names renamed))
          (if (null? bindings)
              `(let ,(map (lambda (p) (list (car p) (cdr p))) (apply append renamed)) ,@body)
              `(receive ,(map cdr (car names)) ,(cadar bindings) ,(loop (cdr bindings) (cdr names))))))))
(define-macro (let*-values bindings . body)
  (if (null? bindings)
      `(let () ,@body)
      `(receive ,(caar bindings) ,(cadar bindings) (let*-values ,(cdr bindings) ,@body))))
(define-macro (define-values names expression)
  (let ((all (gensym)))
    `(begin
       (define ,all (receive all ,expression all))
       ,@(let loop ((names names) (k 0))
           (if (null? names) '() (cons `(define ,(car names) (list-ref ,all ,k)) (loop (cdr names) (+ k 1))))))))

