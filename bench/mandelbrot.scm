;; Escape times of the Mandelbrot set on an n by n grid: flonum arithmetic in
;; registers, no data structures.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define iteration-limit 200)

(define (escape-time cr ci)
  (let loop ((zr 0.0) (zi 0.0) (k 0))
    (if (= k iteration-limit)
        k
        (let ((r2 (* zr zr)) (i2 (* zi zi)))
          (if (> (+ r2 i2) 4.0)
              k
              (loop (+ (- r2 i2) cr)
                    (+ (* 2.0 zr zi) ci)
                    (+ k 1)))))))

(define (main n)
  (let ((scale (/ 2.0 (fixnum->flonum n))))
    (let rows ((y 0) (inside 0) (total 0))
      (if (= y n)
          (begin
            (display inside) (newline)
            (display total) (newline))
          (let ((ci (- (* scale (fixnum->flonum y)) 1.0)))
            (let columns ((x 0) (inside inside) (total total))
              (if (= x n)
                  (rows (+ y 1) inside total)
                  (let ((k (escape-time (- (* scale (fixnum->flonum x)) 1.5) ci)))
                    (columns (+ x 1)
                             (if (= k iteration-limit) (+ inside 1) inside)
                             (+ total k))))))))))

(main (size-argument 1200))
