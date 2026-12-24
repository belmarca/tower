;;; tower-utf-8.scm -- conversions between bytes and characters, also of bytes that are not UTF-8: a byte
;;; that does not start a well-formed sequence stands for one character, of the same number.

(import (scheme base) (scheme char) (check))

;; What the conversion should give, as a list of code points. Table 3-7 of the Unicode standard: for
;; the lead bytes from .. to, the number of bytes, and the range of the second one.
(define sequences
  '((#xC2 #xDF 2 #x80 #xBF) (#xE0 #xE0 3 #xA0 #xBF) (#xE1 #xEC 3 #x80 #xBF) (#xED #xED 3 #x80 #x9F)
    (#xEE #xEF 3 #x80 #xBF) (#xF0 #xF0 4 #x90 #xBF) (#xF1 #xF3 4 #x80 #xBF) (#xF4 #xF4 4 #x80 #x8F)))
(define (between? low x high) (<= low x high))
(define (well-formed l)                  ; the number of bytes of the sequence at the start of l, or #f
  (let loop ((s sequences))
    (cond ((null? s) #f)
          ((between? (caar s) (car l) (cadr (car s)))
           (let ((n (list-ref (car s) 2)))
             (and (>= (length l) n)
                  (between? (list-ref (car s) 3) (cadr l) (list-ref (car s) 4))
                  (let tails ((l (cddr l)) (k (- n 2)))
                    (or (= k 0) (and (between? #x80 (car l) #xBF) (tails (cdr l) (- k 1)))))
                  n)))
          (else (loop (cdr s))))))
(define (decode l)
  (if (null? l)
      '()
      (let ((n (well-formed l)))
        (if (not n)
            (cons (car l) (decode (cdr l)))
            (let loop ((k 1) (code (modulo (car l) (vector-ref #(0 0 32 16 8) n))) (rest (cdr l)))
              (if (= k n)
                  (cons code (decode rest))
                  (loop (+ k 1) (+ (* code 64) (- (car rest) #x80)) (cdr rest))))))))
(define (encode codes)
  (define (tail code k) (+ #x80 (modulo (quotient code (expt 64 k)) 64)))
  (append-each
   (map (lambda (c)
          (cond ((< c #x80) (list c))
                ((< c #x800) (list (+ #xC0 (quotient c 64)) (tail c 0)))
                ((< c #x10000) (list (+ #xE0 (quotient c 4096)) (tail c 1) (tail c 0)))
                (else (list (+ #xF0 (quotient c 262144)) (tail c 2) (tail c 1) (tail c 0)))))
        codes)))
(define (append-each l) (apply append l))
(define (codes string) (map char->integer (string->list string)))

(define count 0)
(define wrong '())
(define (try l)
  (let* ((string (utf8->string (apply bytevector l))) (expected (decode l)))
    (set! count (+ count 1))
    (if (not (and (equal? (codes string) expected)
                  (equal? (string->utf8 string) (apply bytevector (encode expected)))))
        (set! wrong (cons l wrong)))))

;; The bytes at the ends of all ranges that matter.
(define edges '(#x00 #x41 #x7F #x80 #x8F #x90 #x9F #xA0 #xBF #xC0 #xC1 #xC2 #xC3 #xC4 #xDF
                #xE0 #xE1 #xEC #xED #xEE #xEF #xF0 #xF1 #xF3 #xF4 #xF5 #xFF))
(define tails '(#x41 #x7F #x80 #x8F #x90 #x9F #xA0 #xBF #xC0 #xC2 #xE1 #xFF))
(define (all n lists) (if (= n 0) '(()) (append-each (map (lambda (b) (map (lambda (l) (cons b l)) (all (- n 1) (cdr lists)))) (car lists)))))
(define all-bytes (let loop ((i 255) (l '())) (if (< i 0) l (loop (- i 1) (cons i l)))))

(for-each try (all 1 (list all-bytes)))
(for-each try (all 2 (list all-bytes edges)))
(for-each try (all 3 (list edges edges edges)))
(for-each try (all 4 (list '(#x41 #xE1 #xF0 #xF1 #xF3 #xF4 #xF5) tails tails tails)))
;; Each of these also after 0 to 9 ASCII characters, and before some: whole words may be read at once.
(for-each
 (lambda (l)
   (let loop ((before '()))
     (when (< (length before) 10)
       (try (append before l))
       (try (append before l '(97 98 99 100 101 102 103 104 105)))
       (loop (cons 120 before)))))
 (append (all 1 (list edges)) (all 2 (list '(#xC2 #xC3 #xC4 #xDF #xE1) tails))
         '((#xE2 #x82 #xAC) (#xF0 #x9F #x98 #x80) (#xE2 #x82) (#xF0 #x9F #x98) (#xE2 #x82 #xAC #xFF #xC3 #xA9))))
(check (> count 30000) => #t)
(check wrong => '())

;; A sequence that is cut off by the end of the range is not well-formed.
(define euro (bytevector 97 #xE2 #x82 #xAC 98))
(check (codes (utf8->string euro)) => '(97 #x20AC 98))
(check (codes (utf8->string euro 0 3)) => '(97 #xE2 #x82))
(check (codes (utf8->string euro 2)) => '(#x82 #xAC 98))
(check (codes (utf8->string euro 1 4)) => '(#x20AC))
(check (codes (utf8->string euro 1 1)) => '())
(check (string->utf8 "a\x20AC;b\xE9;" 1 2) => (bytevector #xE2 #x82 #xAC))
(check (string->utf8 "ab\xE9;c" 1 3) => (bytevector 98 #xC3 #xA9))
(finish)
