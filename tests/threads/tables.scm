(import (scheme base) (scheme write) (srfi 18) (srfi 69))

;; Threads that add to a table without a mutex: what is in it may be wrong then, but every call ends (lib/srfi/69.sld). Small tables are
;; made again and again, as an index can only run full while it is small.
(define-record-type point (make-point n) point? (n point-n))
(define (hammer name key)
  (let* ((table (make-hash-table eq?))
         (keys (let ((v (make-vector 64))) (do ((i 0 (+ i 1))) ((= i 64) v) (vector-set! v i (key i)))))
         (worker (lambda (i)
                   (lambda ()
                     (do ((r 0 (+ r 1))) ((= r 20000))
                       (if (= i 0) (set! table (make-hash-table eq?)))
                       (guard (e (#t #f))              ; an answer may be wrong, and so may an index be that somebody else has replaced
                         (do ((k 0 (+ k 1))) ((= k 3)) (hash-table-set! table (vector-ref keys (modulo (+ r i (* 4 k)) 64)) r)))))))
         (threads (map (lambda (i) (make-thread (worker i))) '(0 1 2 3))))
    (for-each thread-start! threads)
    (for-each thread-join! threads)
    (display "ok ") (display name) (newline)))

(hammer "fixnums" (lambda (i) i))                        ; a place from the code of the key: `place!'
(hammer "records" make-point)                            ; from its address: %address-fill!
