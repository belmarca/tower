;; A program that keeps much data, and computes: a table of records in which now and
;; then one is replaced, while each step makes short-lived lists.
;;
;;     live-data [records in thousands] [steps in thousands] [steps between replacements]
;;
;; A record takes some 200 bytes: 1500 thousand are 300 MB. For bench/collectors.py; not in bench.toml, as there is no program in C.

(define-record item key name values next)

(define (argument i default)
  (let ((l (command-line)))
    (if (> (length l) i) (string->number (list-ref l i)) default)))
(define size (* 1000 (argument 0 1500)))
(define steps (* 1000 (argument 1 4000)))
(define interval (argument 2 16))

(define (new-item key)
  (make-item key (number->string key) (vector key (+ key 1) (* 0.5 key) '() #f #t) (iota 6 key)))

(define items (make-vector size #f))
(let loop ((i 0)) (if (< i size) (begin (vector-set! items i (new-item i)) (loop (+ i 1)))))

(define (sum l) (fold-left + 0 l))

(define (run steps)
  (let loop ((i 0) (random 1) (total 0))
    (if (= i steps)
        total
        (let* ((random (bitwise-and (+ (* random 214013) 2531011) 1073741823))
               (x (vector-ref items (remainder (quotient random 8) size))))
          (if (= 0 (remainder i interval))
              (vector-set! items (remainder (item-key x) size) (new-item (item-key x))))
          (loop (+ i 1) random
                (bitwise-and (+ total (sum (map (lambda (y) (+ y i)) (item-next x)))) 1073741823))))))

(print (run steps))
