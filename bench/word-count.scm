;; Write a text of n pseudo random words into a byte string, then cut it into
;; words and count each in a hash table with string keys.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

;; The "minimal standard" generator of Park and Miller.
(define (next-random x) (remainder (* x 16807) 2147483647))

(define max-word-length 6)

;; Append word number k to the text at position i: k in base 26, at least two
;; letters, and a space. Returns the position after it.
(define (write-word! text i k)
  (byte-set! text i (+ 97 (remainder k 26)))
  (byte-set! text (+ i 1) (+ 97 (remainder (quotient k 26) 26)))
  (let loop ((i (+ i 2)) (k (quotient k 676)))
    (if (= k 0)
        (begin
          (byte-set! text i 32)
          (+ i 1))
        (begin
          (byte-set! text i (+ 97 (remainder k 26)))
          (loop (+ i 1) (quotient k 26))))))

;; Word numbers are products of two random numbers, so that some words are much
;; more frequent than others.
(define (make-text n)
  (let ((text (make-string (* n (+ max-word-length 1)) 32)))
    (let loop ((count 0) (i 0) (x 42))
      (if (= count n)
          text
          (let* ((y (next-random x)) (z (next-random y)))
            (loop (+ count 1)
                  (write-word! text i (* (remainder y 400) (remainder z 400)))
                  z))))))

(define (letter? b) (and (>= b 97) (<= b 122)))

(define (word-end text i n)
  (if (and (< i n) (letter? (byte-ref text i)))
      (word-end text (+ i 1) n)
      i))

;; Count the words of text in table. Returns the list of distinct words.
(define (count-words! table text)
  (let ((n (string-length text)))
    (let loop ((i 0) (distinct '()))
      (cond ((= i n) distinct)
            ((letter? (byte-ref text i))
             (let* ((end (word-end text i n))
                    (word (substring text i end))
                    (count (table-ref table word 0)))
               (table-set! table word (+ count 1))
               (loop end (if (= count 0) (cons word distinct) distinct))))
            (else (loop (+ i 1) distinct))))))

(define (sum-of-bytes s)
  (let ((n (string-length s)))
    (let loop ((i 0) (sum 0))
      (if (= i n) sum (loop (+ i 1) (+ sum (byte-ref s i)))))))

;; Print the numbers of words and of distinct words, the highest count, and a
;; checksum over words and counts.
(define (print-summary table distinct)
  (let loop ((l distinct) (words 0) (different 0) (highest 0) (checksum 0))
    (if (null? l)
        (for-each (lambda (x) (display x) (newline))
                  (list words different highest checksum))
        (let ((count (table-ref table (car l) 0)))
          (loop (cdr l)
                (+ words count)
                (+ different 1)
                (if (> count highest) count highest)
                (+ checksum (* count count (sum-of-bytes (car l)))))))))

(define (main n)
  (let ((table (make-table)))
    (print-summary table (count-words! table (make-text n)))))

(main (size-argument 6000000))
