;; Count the dates in a text of 2 MB, with the pattern [0-9]+-[0-9][0-9]?-[0-9][0-9]?
(include "../regexp.scm")

(define (make-text n)                    ; words, numbers and dates, always the same
  (let ((s (make-string n 32)))
    (let loop ((i 0) (r 12345))
      (if (< i (- n 12))
          (let ((r (bitwise-and (+ (* r 1103515245) 12345) 2147483647)))
            (define (digit k) (+ 48 (remainder (shift-right r k) 10)))
            (define (put! k c) (byte-set! s (+ i k) c))
            (case (remainder (shift-right r 16) 8)
              ((0) (put! 0 (digit 4)) (put! 1 (digit 7)) (put! 2 45) (put! 3 (digit 9)) (put! 4 45) (put! 5 (digit 12)) (loop (+ i 7) r))
              ((1 2) (put! 0 (digit 4)) (put! 1 (digit 7)) (put! 2 (digit 11)) (loop (+ i 4) r))
              (else (put! 0 (+ 97 (digit 3) -48)) (put! 1 (+ 97 (digit 8) -48)) (put! 2 45) (put! 3 (+ 97 (digit 13) -48)) (loop (+ i 5) r))))
          s))))

(define text (make-text 2000000))
(define (count-matches search rounds)
  (let loop ((i 0) (n 0) (rounds rounds))
    (let ((end (search text i)))
      (cond (end (loop end (+ n 1) rounds))
            ((> rounds 1) (loop 0 n (- rounds 1)))
            (else n)))))

;;; interpreted
(define pattern (parse-regexp (string-append "[0-9]+-[0-9][0-9]?" "-[0-9][0-9]?")))
(print (count-matches (lambda (s i) (search-regexp pattern s i)) 10))

;;; specialized
(define-regexp find-date "[0-9]+-[0-9][0-9]?-[0-9][0-9]?")
(print (count-matches find-date 10))

;;; by hand
(define (digit-at? s i) (and (< i (string-length s)) (let ((c (byte-ref s i))) (and (>= c 48) (<= c 57)))))
(define (dash-at? s i) (and (< i (string-length s)) (= (byte-ref s i) 45)))
(define (digits s i) (if (digit-at? s i) (digits s (+ i 1)) i))
(define (one-or-two s i) (if (digit-at? s i) (if (digit-at? s (+ i 1)) (+ i 2) (+ i 1)) #f))
(define (find-date s i)
  (if (< i (string-length s))
      (let* ((a (digits s i)) (b (and (> a i) (dash-at? s a) (one-or-two s (+ a 1))))
             (c (and b (dash-at? s b) (one-or-two s (+ b 1)))))
        (or c (find-date s (+ i 1))))
      #f))
(print (count-matches find-date 10))
