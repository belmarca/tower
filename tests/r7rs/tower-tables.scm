;; Hash tables (SRFI 69) while the collector moves the keys, and in several threads
(import (scheme base) (srfi 1) (srfi 69) (tower threads) (check))

(define n 2000)
(define-record-type thing (make-thing number) thing? (number thing-number))
(define (garbage k) (let loop ((i 0) (l '())) (if (< i k) (loop (+ i 1) (if (= 0 (modulo i 100)) '() (cons i l))) (length l))))
(define (thing-key i)                   ; found by address, at least in part
  (case (modulo i 4) ((0) (list i)) ((1) (make-thing i)) ((2) (lambda () i)) (else (string #\a))))

;; One table, looked up by all threads at once while each of them makes garbage
(define keys (map thing-key (iota n)))
(define others (map thing-key (iota n)))
(define (look table key-of)
  (define (wrong)
    (let loop ((round 0) (wrong 0))
      (if (= round 10)
          wrong
          (loop (+ round 1)
                (fold (lambda (key i wrong)
                        (if (= 0 (modulo i 50)) (garbage 2000))
                        (+ wrong (if (eqv? (hash-table-ref/default table (key-of key) #f) i) 0 1)))
                      wrong keys (iota n))))))
  (apply + (map thread-join (map (lambda (i) (spawn wrong)) (iota 6)))))
(define by-address (make-hash-table eq?))
(for-each (lambda (key i) (hash-table-set! by-address key i)) keys (iota n))
(check (look by-address (lambda (key) key)) => 0)
(define mixed (make-hash-table equal?))
(for-each (lambda (key i) (hash-table-set! mixed (list 'key key i) i)) (map (lambda (key) (if (procedure? key) key (list key))) keys) (iota n))
(define places (alist->hash-table (map cons keys (iota n)) eq?))
(check (look mixed (lambda (key) (list 'key (if (procedure? key) key (list key)) (hash-table-ref places key)))) => 0)
(check (count (lambda (key) (hash-table-exists? by-address key)) others) => 0)

;; Each thread has its own table: keys come and go while they move, and the size stays
(define (churn seed)
  (let ((table (make-hash-table eq?)) (live (make-vector 100 #f)))
    (let loop ((i 0) (wrong 0))
      (if (= i 20000)
          (list wrong (hash-table-size table))
          (let* ((place (modulo (* i seed) 100)) (old (vector-ref live place)) (new (list i)))
            (if (= 0 (modulo i 500)) (garbage 5000))
            (let ((ok? (or (not old) (eqv? (hash-table-ref/default table old #f) (car old)))))
              (if old (hash-table-delete! table old))
              (hash-table-set! table new i)
              (vector-set! live place new)
              (loop (+ i 1) (if ok? wrong (+ wrong 1)))))))))
(check (map thread-join (map (lambda (seed) (spawn (lambda () (churn seed)))) '(1 3 7 9))) => (make-list 4 '(0 100)))

;; Several threads change one table, with a mutex
(define shared (make-hash-table equal?))
(define lock (new-mutex))
(for-each thread-join
  (map (lambda (t)
         (spawn (lambda ()
                  (for-each (lambda (i) (with-mutex lock (hash-table-update!/default shared (list 'n (modulo i 300)) (lambda (x) (+ x 1)) 0))) (iota 3000)))))
       (iota 4)))
(check (list (hash-table-size shared) (hash-table-fold shared (lambda (k v sum) (+ v sum)) 0)) => '(300 12000))

(finish)
