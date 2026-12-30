;;; gambit-more.scm -- part of gambit.sld: what Gerbil's own compiler does not use, but the programs of its benchmarks do.

(define (|##read| . l) (apply read l))
(define (|##call-with-values| producer consumer) (call-with-values producer consumer))
;; For flonums only, by their names in Gambit
(define |##fl+| (case-lambda ((a b) (+ a b)) ((a b c) (+ (+ a b) c)) ((a) a) (() 0.) ((a b . l) (apply |##fl+| (+ a b) l))))
(define |##fl-| (case-lambda ((a b) (- a b)) ((a) (- a))))
(define |##fl*| (case-lambda ((a b) (* a b)) ((a b c) (* (* a b) c)) ((a) a) (() 1.) ((a b . l) (apply |##fl*| (* a b) l))))
(define (|##fl/| a b) (/ a b))
(define (|##fl<| a b) (< a b))
(define (|##flmin| a b) (if (< a b) a b))
(define (|##flmax| a b) (if (> a b) a b))
(define (|##flzero?| a) (= a 0.))
(define (|##flnegative?| a) (< a 0.))
(define (|##flsqrt| a) (sqrt a))
(define (|##fixnum->flonum| a) (inexact a))
(define (|##fxeven?| a) (eq? (|##fxand| a 1) 0))
(define (|##f64vector-length| v) (f64vector-length v))
(define (|##f64vector-set!| v i x) (f64vector-set! v i x))
(define (|##vector-copy| v) (vector-copy v))
(define (|##u8vector-copy| v) (bytevector-copy v))
(define (|##make-u8vector| n . fill) (apply make-bytevector n fill))
(define (|##set-box!| b x) (set-box! b x))
(define (u8vector->list v) (let loop ((i (- (bytevector-length v) 1)) (l '())) (if (< i 0) l (loop (- i 1) (cons (bytevector-u8-ref v i) l)))))
(define |##continuation-return| (case-lambda ((k x) ((continuation-go k) x)) ((k . l) (apply (continuation-go k) l))))
;; For Gerbil's library and its tests
(define (|##fixnum-width|) 61)
(define (|##with-exception-catcher| handler thunk) (with-exception-catcher handler thunk))
(define (|##os-path-normalize-directory| path) (path-normalize (or path (real-path "."))))
(define (|##still-copy| x) (if (vector? x) (vector-copy x) (|##structure-copy| x)))     ; nothing here has to know that it stays where it is
(define (|##interp-procedure?| x) #f)     ; there are only closures: a procedure is its own code
(define (|##closure-code| x) x)
;; Our scheduler has its own ticks: what a program sets is remembered
(define heartbeat-interval .01)
(define (|##get-heartbeat-interval!| v i) (f64vector-set! v i heartbeat-interval))
(define (|##set-heartbeat-interval!| seconds) (set! heartbeat-interval (if (negative? seconds) 0. seconds)))
