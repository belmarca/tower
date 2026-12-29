;;; gambit-inline.scm -- part of gambit.sld: what stands for the known texts of JavaScript, gambit-known.scm. Each procedure does what its text does
;;; for the arguments that Gerbil gives it; with any other, or where there is no JavaScript, the text runs as before (js-inline-expression).

;; A number as JavaScript gets it: a fixnum beyond 32 bits is a BigInt there, so it is not one of these.
(define (js-int? x) (and (fixnum? x) (<= -2147483648 x 2147483647)))
(define (bytes-at? v k n) (and (bytevector? v) (fixnum? k) (<= 0 k) (<= k (- (bytevector-length v) n)) (= (in-javascript?) 1)))
;; What JavaScript returns: a NaN loses its sign and payload on the way
(define (js-flonum x) (if (= x x) x +nan.0))

(define (|%js:float-ref| text v k)
  (if (bytes-at? v k 4) (js-flonum (%bytes-float v k)) (js-inline-expression text v k)))
(define (|%js:double-ref| text v k)
  (if (bytes-at? v k 8) (js-flonum (%bytes-double v k)) (js-inline-expression text v k)))
;; A NaN is written as JavaScript's own, with these bytes
(define js-nan-float (bytevector 0 0 192 127))
(define js-nan-double (bytevector 0 0 0 0 0 0 248 127))
(define (|%js:float-set!| text v k x)
  (cond ((not (and (bytes-at? v k 4) (or (flonum? x) (js-int? x)))) (js-inline-statement text v k x))
        ((= x x) (%set-bytes-float! v k (inexact x)) (|##void|))
        (else (bytevector-copy! v k js-nan-float) (|##void|))))
(define (|%js:double-set!| text v k x)
  (cond ((not (and (bytes-at? v k 8) (or (flonum? x) (js-int? x)))) (js-inline-statement text v k x))
        ((= x x) (%set-bytes-double! v k (inexact x)) (|##void|))
        (else (bytevector-copy! v k js-nan-double) (|##void|))))

;; Math.imul keeps the low 32 bits of the product, and the mask the low 29 of these
(define (|%js:fnv| text h b)
  (if (and (js-int? h) (js-int? b) (= (in-javascript?) 1))
      (|##fxand| (|##fx*| (|##fxand| (|##fxxor| h b) #x1fffffff) 16777619) #x1fffffff)
      (js-inline-expression text h b)))

(define (|%js:symbol| text s) (if (and (string? s) (= (in-javascript?) 1)) (string->symbol s) (js-inline-expression text s)))
(define (|%js:keyword| text s) (if (and (string? s) (= (in-javascript?) 1)) (string->keyword s) (js-inline-expression text s)))

(define (|%js:memcmp| text a b)
  (if (and (bytevector? a) (bytevector? b) (= (in-javascript?) 1))
      (let ((n (bytevector-length a)))
        (if (not (= n (bytevector-length b))) 1
            (let loop ((i 0) (r 0))
              (if (= i n) r (loop (+ i 1) (bitwise-ior r (bitwise-xor (bytevector-u8-ref a i) (bytevector-u8-ref b i))))))))
      (js-inline-expression text a b)))

;; "x instanceof Foreign && ...": nothing but an object of JavaScript is one
(define (|%js:of-object| text x . more)
  (if (and (not (js-foreign? x)) (= (in-javascript?) 1)) #f (apply js-inline-expression text x more)))

;; Below 2^29 either way, the result is a fixnum; above, the bridge gives a flonum, and does so again
(define (|%js:int-ref| text v)
  (if (bytes-at? v 0 4)
      (let ((top (bytevector-u8-ref v 3)))
        (let ((n (+ (bytevector-u8-ref v 0) (* 256 (bytevector-u8-ref v 1)) (* 65536 (bytevector-u8-ref v 2)) (* 16777216 (if (< top 128) top (- top 256))))))
          (if (<= -536870912 n 536870911) n (inexact n))))
      (js-inline-expression text v)))
