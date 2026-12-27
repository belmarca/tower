;; Raw doubles: a plain loop, one low-level procedure for a whole expression, and BLAS, to compare with numpy-kernels.py. See docs/ARRAYS.md.
;;     bin/tower --core bench/arrays/kernels.scm -o k && ./k          CFLAGS="-O3 -march=native" for AVX
(define-layout (doubles value 2) (header word) (start address))
;; r = a*b + 2.5*c - a : one loop, checks before it
(define-primitive (%kernel! (r value) (a value) (b value) (c value) (n value)) void
  (let ((r (doubles-start r)) (a (doubles-start a)) (b (doubles-start b)) (c (doubles-start c)))
    (for (i 0 (fixnum->word n))
      (let ((k (shift-left i 3)))
        (store-double! (+ r k) (- (+ (* (load-double (+ a k)) (load-double (+ b k))) (* 2.5 (load-double (+ c k)))) (load-double (+ a k))))))))
(define-primitive (%sum (a value) (n value)) double
  (let ((a (doubles-start a)) (s 0.0)) (for (i 0 (fixnum->word n)) (set! s (+ s (load-double (+ a (shift-left i 3)))))) s))
;; row r += x * row b: the inner loop of a matrix product
(define-primitive (%axpy! (r value) (i value) (b value) (j value) (x double) (n value)) void
  (let ((r (+ (doubles-start r) (shift-left (fixnum->word i) 3))) (b (+ (doubles-start b) (shift-left (fixnum->word j) 3))))
    (for (i 0 (fixnum->word n)) (let ((k (shift-left i 3))) (store-double! (+ r k) (+ (load-double (+ r k)) (* x (load-double (+ b k)))))))))
(define (plain! r a b c n) (let loop ((i 0)) (if (< i n) (begin (f64vector-set! r i (- (+ (* (f64vector-ref a i) (f64vector-ref b i)) (* 2.5 (f64vector-ref c i))) (f64vector-ref a i))) (loop (+ i 1))))))
(define (matmul-plain! r a b n)
  (let li ((i 0)) (if (< i n) (begin (let lk ((k 0)) (if (< k n) (let ((x (f64vector-ref a (+ (* i n) k))) (ri (* i n)) (bk (* k n)))
     (let lj ((j 0)) (if (< j n) (begin (f64vector-set! r (+ ri j) (+ (f64vector-ref r (+ ri j)) (* x (f64vector-ref b (+ bk j))))) (lj (+ j 1))))) (lk (+ k 1))))) (li (+ i 1))))))
(define (matmul-kernel! r a b n)
  (let li ((i 0)) (if (< i n) (begin (let lk ((k 0)) (if (< k n) (begin (%axpy! r (* i n) b (* k n) (f64vector-ref a (+ (* i n) k)) n) (lk (+ k 1))))) (li (+ i 1))))))
(host-link (c "/usr/lib/x86_64-linux-gnu/openblas-pthread/libblas.so.3"))
(host-declare (c "void dgemm_(const char*, const char*, const int*, const int*, const int*, const double*, const double*, const int*, const double*, const int*, const double*, double*, const int*);
#define D(v) ((double *)((v) - ((v) & 7) + 8))"))
;; Columns and rows change places: the product of the transposed matrices, the other way round
(define-host (dgemm (r any) (a any) (b any) (n int)) void (c "{ double one = 1, zero = 0; dgemm_(\"N\", \"N\", &n, &n, &n, &one, D(b), &n, D(a), &n, &zero, D(r), &n); }"))
(define (f64vector-fill r n) (let loop ((i 0)) (if (< i n) (begin (f64vector-set! r i 0.0) (loop (+ i 1))))))
(define (fill n f) (let ((v (make-f64vector n 0.0))) (let loop ((i 0)) (if (< i n) (begin (f64vector-set! v i (f i)) (loop (+ i 1))) v))))
(define (best runs f) (let loop ((r 0) (b 1000000000000)) (if (= r runs) b (let ((s (%clock))) (f) (loop (+ r 1) (min b (- (%clock) s)))))))
(define (show name runs f) (print name " " (quotient (best runs f) 1000) " us"))
(define (vectors n)
  (let ((a (fill n (lambda (i) (fixnum->flonum (remainder i 7))))) (b (fill n (lambda (i) (fixnum->flonum (remainder i 5))))) (c (fill n (lambda (i) 0.5))) (r (make-f64vector n 0.0)))
    (show (list 'plain n) 30 (lambda () (plain! r a b c n)))
    (show (list 'kernel n) 30 (lambda () (%kernel! r a b c n)))
    (show (list 'sum n) 30 (lambda () (%sum r n)))
    (print (%sum r n))))
(vectors 10000) (vectors 1000000)
(let* ((n 512) (nn (* n n)) (a (fill nn (lambda (i) (fixnum->flonum (remainder i 7))))) (b (fill nn (lambda (i) (fixnum->flonum (remainder i 5))))) (r (make-f64vector nn 0.0)))
  (show "matmul 512 plain" 2 (lambda () (f64vector-fill r nn) (matmul-plain! r a b n))) (print (%sum r nn))
  (show "matmul 512 kernel" 3 (lambda () (f64vector-fill r nn) (matmul-kernel! r a b n))) (print (%sum r nn))
  (show "matmul 512 dgemm" 5 (lambda () (dgemm r a b n))) (print (%sum r nn)))
