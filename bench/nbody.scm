;; The n-body simulation from the Computer Language Benchmarks Game: the Sun
;; and the four giant planets, one mutable record of flonums per body.

(define (size-argument default)
  (let ((args (command-line)))
    (if (null? args) default (string->number (car args)))))

(define-record body x y z vx vy vz mass)

(define pi 3.141592653589793)
(define solar-mass (* 4.0 pi pi))
(define days-per-year 365.24)

;; Velocities are given per day, masses relative to the Sun.
(define (planet x y z vx vy vz mass)
  (make-body x y z
             (* vx days-per-year) (* vy days-per-year) (* vz days-per-year)
             (* mass solar-mass)))

(define bodies
  (vector
   (planet 0.0 0.0 0.0 0.0 0.0 0.0 1.0)                              ; Sun
   (planet 4.84143144246472090 -1.16032004402742839 -0.103622044471123109 ; Jupiter
           0.00166007664274403694 0.00769901118419740425 -0.0000690460016972063023
           0.000954791938424326609)
   (planet 8.34336671824457987 4.12479856412430479 -0.403523417114321381  ; Saturn
           -0.00276742510726411831 0.00499852801234917238 0.0000230417297573763929
           0.000285885980666130812)
   (planet 12.8943695621391310 -15.1111514016986312 -0.223307578892655734 ; Uranus
           0.00296460137564761618 0.00237847173959480950 -0.0000296589568540237556
           0.0000436624404335156298)
   (planet 15.3796971148509165 -25.9193146099879641 0.179258772950371181  ; Neptune
           0.00268067772490389322 0.00162824170038242295 -0.0000951592254519715870
           0.0000515138902046611451)))

(define body-count (vector-length bodies))

(define (square x) (* x x))

;; Give the Sun the momentum that makes the total momentum zero.
(define (offset-momentum!)
  (let loop ((i 0) (px 0.0) (py 0.0) (pz 0.0))
    (if (< i body-count)
        (let* ((b (vector-ref bodies i)) (m (body-mass b)))
          (loop (+ i 1)
                (+ px (* (body-vx b) m))
                (+ py (* (body-vy b) m))
                (+ pz (* (body-vz b) m))))
        (let ((sun (vector-ref bodies 0)))
          (set-body-vx! sun (/ (- px) solar-mass))
          (set-body-vy! sun (/ (- py) solar-mass))
          (set-body-vz! sun (/ (- pz) solar-mass))))))

(define (energy)
  (let loop ((i 0) (e 0.0))
    (if (= i body-count)
        e
        (let* ((a (vector-ref bodies i))
               (kinetic (* 0.5 (body-mass a)
                           (+ (square (body-vx a)) (square (body-vy a)) (square (body-vz a))))))
          (let inner ((j (+ i 1)) (e (+ e kinetic)))
            (if (= j body-count)
                (loop (+ i 1) e)
                (let* ((b (vector-ref bodies j))
                       (dx (- (body-x a) (body-x b)))
                       (dy (- (body-y a) (body-y b)))
                       (dz (- (body-z a) (body-z b)))
                       (distance (flsqrt (+ (* dx dx) (* dy dy) (* dz dz)))))
                  (inner (+ j 1)
                         (- e (/ (* (body-mass a) (body-mass b)) distance))))))))))

;; Change the velocities of a and b by their mutual attraction during dt.
(define (attract! a b dt)
  (let* ((dx (- (body-x a) (body-x b)))
         (dy (- (body-y a) (body-y b)))
         (dz (- (body-z a) (body-z b)))
         (d2 (+ (* dx dx) (* dy dy) (* dz dz)))
         (magnitude (/ dt (* d2 (flsqrt d2))))
         (ma (* (body-mass a) magnitude))
         (mb (* (body-mass b) magnitude)))
    (set-body-vx! a (- (body-vx a) (* dx mb)))
    (set-body-vy! a (- (body-vy a) (* dy mb)))
    (set-body-vz! a (- (body-vz a) (* dz mb)))
    (set-body-vx! b (+ (body-vx b) (* dx ma)))
    (set-body-vy! b (+ (body-vy b) (* dy ma)))
    (set-body-vz! b (+ (body-vz b) (* dz ma)))))

(define (move! b dt)
  (set-body-x! b (+ (body-x b) (* dt (body-vx b))))
  (set-body-y! b (+ (body-y b) (* dt (body-vy b))))
  (set-body-z! b (+ (body-z b) (* dt (body-vz b)))))

(define (advance! dt)
  (do ((i 0 (+ i 1))) ((= i body-count))
    (let ((a (vector-ref bodies i)))
      (do ((j (+ i 1) (+ j 1))) ((= j body-count))
        (attract! a (vector-ref bodies j) dt))))
  (do ((i 0 (+ i 1))) ((= i body-count))
    (move! (vector-ref bodies i) dt)))

;; Energies are about -0.169; print nine decimals, as an integer.
(define (print-energy)
  (display (flonum->fixnum (* 1e9 (energy))))
  (newline))

(define (main steps)
  (offset-momentum!)
  (print-energy)
  (do ((i 0 (+ i 1))) ((= i steps))
    (advance! 0.01))
  (print-energy))

(main (size-argument 5000000))
