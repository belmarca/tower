;; An error whose cause is long gone when it happens.
(define-record cart items total)
(define prices '((apple . 3) (pear . 4) (plum . "5") (fig . 6)))

(define (add-item! cart name)
  (let ((price (cdr (assq name prices))))
    (set-cart-items! cart (cons name (cart-items cart)))
    (set-cart-total! cart price)))

;; Takes time, and memory: things move.
(define (busy n) (let loop ((i 0) (l '())) (if (= i n) (length l) (loop (+ i 1) (cons i '())))))

(define (weights v)
  (let loop ((i 0) (divisor 21) (sum 0))
    (if (= i (vector-length v))
        sum
        (begin
          (busy 400000)
          (loop (+ i 1) (- divisor 3) (+ sum (share (vector-ref v i) divisor)))))))
(define (share x divisor)
  (if (<= divisor 0) (error "cannot share" x divisor))
  (busy 10)
  (quotient x divisor))

(define cart (make-cart '() 0))
(print "shopping")
(for-each (lambda (n) (add-item! cart n)) '(apple pear plum))
(define v (make-vector 10 1))
(busy 5000000)
(vector-set! v 8 100)
(print "weights")
(busy 3000000)
(print (weights v))
