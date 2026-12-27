;;; BLAS and LAPACK for matrices in vectors of raw doubles, (srfi 160 f64), row after row. The routines are those of netlib.org,
;;; from whatever library is installed: here OpenBLAS or the reference, as libblas.so.3 and liblapack.so.3. Nothing is copied:
;;; C gets the address of the numbers, and the collector does not move them during the call.
;;;
;;; Fortran stores columns, we store rows. So the product a b is asked for as b' a', and a system is solved with a'.

(define-library (blas)
  (export dot axpy! matrix* solve)
  (import (scheme base) (srfi 160 f64) (tower host))
  (begin
    (host-link (c "-l:liblapack.so.3 -l:libblas.so.3"))
    (host-declare (c "
      #define D(v) ((double *)((v) - ((v) & 7) + 8))   /* the numbers of an f64vector */
      double ddot_(const int *, const double *, const int *, const double *, const int *);
      void daxpy_(const int *, const double *, const double *, const int *, double *, const int *);
      void dgemm_(const char *, const char *, const int *, const int *, const int *, const double *, const double *, const int *,
                  const double *, const int *, const double *, double *, const int *);
      void dgesv_(const int *, const int *, double *, const int *, int *, double *, const int *, int *);
      static const int one = 1; static const double unit = 1, zero = 0;"))
    (define-host (ddot (n int) (x any) (y any)) double (c "ddot_(&n, D(x), &one, D(y), &one)"))
    (define-host (daxpy (n int) (a double) (x any) (y any)) void (c "daxpy_(&n, &a, D(x), &one, D(y), &one)"))
    (define-host (dgemm (m int) (k int) (n int) (a any) (b any) (r any)) void
      (c "dgemm_(\"N\", \"N\", &n, &m, &k, &unit, D(b), &n, D(a), &k, &zero, D(r), &n)"))
    (define-host (dgesv (n int) (a any) (x any)) int
      (c "{ int info, *pivots = malloc(n * sizeof(int)); if (!pivots) return -1;
            dgesv_(&n, &one, D(a), &n, pivots, D(x), &n, &info); free(pivots); return info; }"))

    ;; C trusts us: so the sizes are tested here.
    (define (need who v n) (if (not (= (f64vector-length v) n)) (error (string-append who ": wrong size") (f64vector-length v) n)))

    (define (dot x y) (need "dot" y (f64vector-length x)) (ddot (f64vector-length x) x y))
    (define (axpy! a x y) (need "axpy!" y (f64vector-length x)) (daxpy (f64vector-length x) (inexact a) x y))   ; y += a x

    ;; a: m x k, b: k x n
    (define (matrix* m k n a b)
      (need "matrix*" a (* m k)) (need "matrix*" b (* k n))
      (let ((r (make-f64vector (* m n) 0.0))) (if (< 0 (* m k n)) (dgemm m k n a b r)) r))

    ;; The x with a x = b
    (define (solve a b)
      (let* ((n (f64vector-length b)) (columns (make-f64vector (* n n) 0.0)) (x (f64vector-copy b)))
        (need "solve" a (* n n))
        (do ((i 0 (+ i 1))) ((= i n))
          (do ((j 0 (+ j 1))) ((= j n)) (f64vector-set! columns (+ (* j n) i) (f64vector-ref a (+ (* i n) j)))))
        (if (and (> n 0) (not (= 0 (dgesv n columns x)))) (error "solve: the matrix is singular"))
        x))))
