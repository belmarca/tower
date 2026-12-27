;; src/counted.scm: loops over vectors whose tests are made once for up to 1024 rounds. Each result is compared with that of the
;; same loop in `slowly', which goes through unknown procedures, so that it stays as it is.
(import (scheme base) (scheme write) (srfi 160 f64) (tower threads) (check))

(define (check-same name got expected) (check (list name got) => (list name expected)))

(define hidden (list f64vector-ref f64vector-set! + * < =))    ; the compiler does not know what is taken from here
(define (hide k) (let loop ((l hidden) (k k)) (if (= k 0) (car l) (loop (cdr l) (- k 1)))))
(define-values (ref put! plus times less same) (values (hide 0) (hide 1) (hide 2) (hide 3) (hide 4) (hide 5)))
(set! ref ref) (set! put! put!) (set! plus plus) (set! times times) (set! less less) (set! same same)

(define (numbers n) (f64vector-unfold (lambda (i seed) (values (/ (inexact (- (modulo (* i 37) 101) 50)) 8.0) seed)) n 0))
;; What a loop does: its value or that it fails, and the vector afterwards.
(define (outcome f v)
  (let ((r (call/cc (lambda (k) (with-exception-handler (lambda (e) (k 'error)) (lambda () (f v)))))))
    (list r (f64vector->list v))))
(define-syntax both                     ; the same body with the known operations and with the hidden ones
  (syntax-rules ()
    ((_ name size (ref1 put1 plus1 times1 less1 same1) f)
     (check-same name (outcome (let-ops (ref1 put1 plus1 times1 less1 same1) (f64vector-ref f64vector-set! + * < =) f) (numbers size))
            (outcome (let-ops (ref1 put1 plus1 times1 less1 same1) (ref put! plus times less same) f) (numbers size))))))
(define-syntax let-ops
  (syntax-rules ()
    ((_ (a b c d e f) (a1 b1 c1 d1 e1 f1) body)
     (let-syntax ((a (syntax-rules () ((_ . x) (a1 . x)))) (b (syntax-rules () ((_ . x) (b1 . x)))) (c (syntax-rules () ((_ . x) (c1 . x))))
                  (d (syntax-rules () ((_ . x) (d1 . x)))) (e (syntax-rules () ((_ . x) (e1 . x)))) (f (syntax-rules () ((_ . x) (f1 . x)))))
       body))))

(define sizes '(0 1 2 3 7 8 9 1023 1024 1025 1026 2048 2049 3000))
(define (try size from to by offset)
  (define what (list size from to by offset))
  (both (cons 'scale what) size (r p a m l s)
        (lambda (v) (let loop ((i from)) (if (l i to) (begin (p v i (m 1.5 (r v i))) (loop (a i 1))) i))))
  (both (cons 'shift what) size (r p a m l s)          ; reads what it has written, or will write
        (lambda (v) (let loop ((i from)) (if (l i to) (begin (p v i (a (r v (a i offset)) 1.0)) (loop (a i 1))) i))))
  (both (cons 'until-same what) size (r p a m l s)
        (lambda (v) (do ((i from (a i 1))) ((or (s i to) (l 5000 i)) i) (p v (a offset i) (r v i)))))
  (both (cons 'steps what) size (r p a m l s)
        (lambda (v) (let loop ((i from) (sum 0.0)) (if (l i to) (loop (a i 3) (a sum (r v (m i 2)))) sum))))
  (both (cons 'fixed-element what) size (r p a m l s)  ; an element that is the same in all rounds, but changes
        (lambda (v) (let loop ((i from)) (if (l i to) (begin (p v i (a (r v i) (r v 2))) (p v 1 (r v i)) (loop (a i 1))) i)))))

(for-each (lambda (n)
            (try n 0 n 1 0) (try n 0 (+ n 1) 1 0) (try n 0 (- n 1) 1 1) (try n 3 n 1 -1) (try n 3 n 1 -3) (try n 0 n 1 2) (try n -1 n 1 0)
            (try n 5 2 1 0) (try n 0 (quotient n 2) 1 0) (try n 0 (inexact n) 1 0) (try n 0 (+ n 1/2) 1 0) (try n 0. n 1 0) (try n 1 n 1 -1.))
          sizes)
(try 100 (- (expt 2 60) 5) (- (expt 2 60) 1) 1 0)      ; where fixnums end
(try 100 (- (expt 2 60) 5) (+ (expt 2 60) 3) 1 0)
(try 100 0 100 1 (- (expt 2 60) 50))

;; A sum that leaves the fixnums in the middle of the loop, and is no index.
(define (convert! v offset) (let loop ((i 0)) (if (< i 100) (begin (f64vector-set! v i (inexact (+ i offset))) (loop (+ i 1))))))
(define (convert-slowly! v offset) (let loop ((i 0)) (if (< i 100) (begin (f64vector-set! v i (inexact (plus i offset))) (loop (+ i 1))))))
(for-each (lambda (offset) (check-same 'convert (outcome (lambda (v) (convert! v offset) 0) (numbers 100)) (outcome (lambda (v) (convert-slowly! v offset) 0) (numbers 100))))
          (list 0 -5 (- (expt 2 60) 50) (- (expt 2 60) 100) (- (expt 2 60)) (expt 2 70)))

(define (dot a b n) (let loop ((i 0) (s 0.0)) (if (< i n) (loop (+ i 1) (+ s (* (f64vector-ref a i) (f64vector-ref b i)))) s)))
(define (product! r a b n)
  (do ((i 0 (+ i 1))) ((= i n))
    (do ((k 0 (+ k 1))) ((= k n))
      (do ((j 0 (+ j 1))) ((= j n))
        (let ((at (+ (* i n) j)))
          (f64vector-set! r at (+ (f64vector-ref r at) (* (f64vector-ref a (+ (* i n) k)) (f64vector-ref b (+ (* k n) j))))))))))
(let ((a (numbers 1600)) (r (make-f64vector 1600 0.0)))
  (product! r a a 40)
  (check-same 'product (f64vector-ref r 1599) (let loop ((k 0) (s 0.0)) (if (= k 40) s (loop (+ k 1) (+ s (* (f64vector-ref a (+ 1560 k)) (f64vector-ref a (+ (* 40 k) 39)))))))))
(check-same 'no-vector (outcome (lambda (v) (dot v (vector 1. 2.) 2)) (numbers 2)) (list 'error (f64vector->list (numbers 2))))

;; Ordinary vectors: elements of all kinds, tests that stay, stores before and after them, and counters that fall.
(define vector-hidden (list vector-ref vector-set!))
(define vref (let loop ((l vector-hidden) (k 0)) (if (= k 0) (car l) (loop (cdr l) (- k 1)))))
(define vput! (let loop ((l vector-hidden) (k 1)) (if (= k 0) (car l) (loop (cdr l) (- k 1)))))
(set! vref vref) (set! vput! vput!)
(define minus (car (list - vector-hidden))) (set! minus minus)
(define (vector-outcome f v)
  (let ((r (call/cc (lambda (k) (with-exception-handler (lambda (e) (k 'error)) (lambda () (f v)))))))
    (list r (vector->list v))))
(define-syntax both-ways
  (syntax-rules ()
    ((_ name make (ref1 put1 plus1 times1 less1 same1) f)
     (check-same name (vector-outcome (let-ops (ref1 put1 plus1 times1 less1 same1) (vector-ref vector-set! + * < =) f) make)
            (vector-outcome (let-ops (ref1 put1 plus1 times1 less1 same1) (vref vput! plus times less same) f) make)))))
(define (elements n strange at)          ; fixnums, or flonums, with something strange at one place
  (let ((v (make-vector n)))
    (do ((i 0 (+ i 1))) ((= i n) v)
      (vector-set! v i (cond ((eqv? i at) strange) ((and (number? strange) (inexact? strange)) (- (modulo (* i 37) 101) 50)) (else (/ (inexact (modulo (* i 37) 101)) 8.0)))))))
(define (try-vector n strange at from to)
  (define what (list n strange at from to))
  (define (new) (elements n strange at))
  (define (integers) (elements n (if (and (number? strange) (inexact? strange)) strange 0.5) at))
  (both-ways (cons 'sum what) (new) (r p a m l s) (lambda (v) (let loop ((i from) (t 0)) (if (l i to) (loop (a i 1) (a t (r v i))) t))))
  (both-ways (cons 'sum-0. what) (new) (r p a m l s) (lambda (v) (let loop ((i from) (t 0.)) (if (l i to) (loop (a i 1) (a t (r v i))) t))))
  (both-ways (cons 'squares what) (integers) (r p a m l s)
             (lambda (v) (let loop ((i from) (t 0)) (if (l i to) (loop (a i 1) (a t (m (r v i) (r v i)))) t))))
  (both-ways (cons 'add! what) (new) (r p a m l s) (lambda (v) (do ((i from (a i 1))) ((s i to) i) (p v i (a (r v i) 1)))))
  (both-ways (cons 'halve! what) (new) (r p a m l s) (lambda (v) (do ((i from (a i 1))) ((s i to) i) (p v i (m (r v i) 0.5)))))
  (both-ways (cons 'huge! what) (new) (r p a m l s) (lambda (v) (do ((i from (a i 1))) ((s i to) i) (p v i (m (r v i) 1e300)))))
  (both-ways (cons 'down what) (new) (r p a m l s)
             (lambda (v) (let loop ((i (a to -1)) (t '())) (if (l i from) t (loop (- i 1) (if (s i 3) (cons (r v i) t) t))))))
  (both-ways (cons 'down! what) (new) (r p a m l s) (lambda (v) (do ((i to (- i 1))) ((s i from) i) (p v (- i 1) (a i (r v (- i 1)))))))
  (both-ways (cons 'down-by-3 what) (new) (r p a m l s) (lambda (v) (do ((i to (- i 3)) (t 0 (a t (m 2 (r v i))))) ((l i from) t))))
  (both-ways (cons 'reverse! what) (new) (r p a m l s)
             (lambda (v) (let loop ((i from) (j (a to -1))) (if (l i j) (let ((t (r v i))) (p v i (r v j)) (p v j t) (loop (a i 1) (- j 1))) i))))
  (both-ways (cons 'two-stores what) (new) (r p a m l s)      ; the second needs a test after the first
             (lambda (v) (let loop ((i from)) (if (l i to) (begin (p v i 7) (p v 0 (a 1 (r v i))) (p v i (a (r v i) (r v 1))) (loop (a i 1))) i))))
  (both-ways (cons 'indirect what) (integers) (r p a m l s)
             (lambda (v) (let loop ((i from) (t 0)) (if (l i to) (loop (a i 1) (a t (r v (r v i)))) t))))
  (both-ways (cons 'unused what) (new) (r p a m l s) (lambda (v) (let loop ((i from)) (if (l i to) (begin (r v i) (loop (a i 1))) i))))
  (both-ways (cons 'search what) (new) (r p a m l s) (lambda (v) (let loop ((i from)) (if (l i to) (if (eqv? (r v i) strange) i (loop (a i 1))) #f)))))
(for-each (lambda (n)
            (for-each (lambda (strange)
                        (try-vector n strange #f 0 n) (try-vector n strange (quotient n 2) 0 n) (try-vector n strange (- n 1) 0 n)
                        (try-vector n strange 0 0 (+ n 1)) (try-vector n strange 5 1 (- n 1)) (try-vector n strange 1 -1 n))
                      (list 3 0.25 1e-300 'symbol 1/3 (expt 2 59) "text")))
          '(1 2 8 60 1030 2050))

(define (matrix-product a b n)           ; the index of b grows by n
  (let ((r (make-vector (* n n) 0)))
    (do ((i 0 (+ i 1))) ((= i n) r)
      (do ((j 0 (+ j 1))) ((= j n))
        (vector-set! r (+ (* i n) j)
                     (do ((k 0 (+ k 1)) (sum 0 (+ sum (* (vector-ref a (+ (* i n) k)) (vector-ref b (+ (* k n) j)))))) ((= k n) sum)))))))
(for-each
 (lambda (a)
   (let ((one (make-vector 900 0)))
     (do ((i 0 (+ i 31))) ((>= i 900)) (vector-set! one i 1))
     (check-same 'matrix (matrix-product a one 30) a) (check-same 'matrix-2 (matrix-product one a 30) a)))
 (list (elements 900 0.5 #f) (elements 900 3 #f)))

;; What is no flonum is not stored as one
(define (fill-outcome fill) (let ((v (make-f64vector 40 1.5))) (list (call/cc (lambda (k) (with-exception-handler (lambda (e) (k 'error)) (lambda () (fill v) 'done)))) v)))
(define ref64 (car hidden)) (define set64 (cadr hidden)) (set! set64 set64) (set! ref64 ref64)
(for-each
 (lambda (x)
   (check-same (list 'fill x) (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (f64vector-set! v i x))))
               (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (set64 v i x)))))
   (check-same (list 'fill-later x) (fill-outcome (lambda (v) (do ((i 0 (+ i 1)) (y 2.5 x)) ((= i 40)) (f64vector-set! v i y))))
               (fill-outcome (lambda (v) (do ((i 0 (+ i 1)) (y 2.5 x)) ((= i 40)) (set64 v i y))))))
 (list 1 1.0 'a 1/2 #f))
(check-same 'constant (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (f64vector-set! v i 1))))
            (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (set64 v i 1)))))
(check-same 'symbol (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (f64vector-set! v i 'a))))
            (fill-outcome (lambda (v) (do ((i 0 (+ i 1))) ((= i 40)) (set64 v i 'a)))))

;; Bytes
(define (bytes-outcome f n) (let ((b (make-bytevector n 7))) (list (call/cc (lambda (k) (with-exception-handler (lambda (e) (k 'error)) (lambda () (f b))))) b)))
(define u8 (car (list bytevector-u8-ref vector-hidden))) (set! u8 u8)
(define u8! (car (list bytevector-u8-set! vector-hidden))) (set! u8! u8!)
(for-each (lambda (n to step)
            (check-same (list 'bytes n to step)
                   (bytes-outcome (lambda (b) (do ((i 0 (+ i 1)) (s 0 (+ s (bytevector-u8-ref b i)))) ((= i to) s) (bytevector-u8-set! b i (* i step)))) n)
                   (bytes-outcome (lambda (b) (do ((i 0 (plus i 1)) (s 0 (plus s (u8 b i)))) ((same i to) s) (u8! b i (times i step)))) n)))
          '(100 100 200 200 300 300 2000) '(100 101 200 200 300 300 2000) '(1 1 1 -1 1 0 0))

;; A loop that goes on for ever lets others run.
(let* ((v (make-f64vector 4096 1.0)) (stop #f)
       (t (spawn (lambda () (let again ((n 0)) (if stop n (begin (dot v v 4096) (again (+ n 1)))))))))
  (sleep 0.02) (set! stop #t)
  (check-same 'others-run (> (thread-join t) 0) #t))

(finish)
