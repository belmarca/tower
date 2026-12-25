;;; program.scm with the tables that Gambit has built in, which are faster than its (srfi 69):
;;;
;;;     gsc -exe -o tables-gambit bench/tables/gambit.scm && ./tables-gambit
;;;
;;; Declared as for ecraven's benchmarks: the usual names mean the usual procedures, and errors are still found.

(declare (standard-bindings) (extended-bindings) (block))

(define-macro (make-hash-table same?) `(make-table test: ,same?))
(define-macro (hash-table-ref/default t key default) `(table-ref ,t ,key ,default))
(define-macro (hash-table-set! t key value) `(table-set! ,t ,key ,value))
(define-macro (hash-table-delete! t key) `(table-set! ,t ,key))
(define-macro (hash-table-size t) `(table-length ,t))
(define-macro (hash-table-walk t f) `(table-for-each ,f ,t))
(define-macro (hash-table-update!/default t key f default)
  (let ((table (gensym)) (k (gensym)))
    `(let ((,table ,t) (,k ,key)) (table-set! ,table ,k (,f (table-ref ,table ,k ,default))))))

(include "program.scm")
