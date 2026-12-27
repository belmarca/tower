;; Places (src/places.scm): fields, parameters and globals whose types come from
;; all stores. Not for the seed, which has no %record-cas!. Prints nothing but the
;; last line if good.

(define failures 0)
(define (check name got wanted)
  (if (not (equal? got wanted))
      (begin (set! failures (+ failures 1))
             (write (list name 'got got 'wanted wanted))
             (newline))))
(define (trapped thunk) (try thunk (lambda (c) 'trapped)))

(define-record sample x y tag)
(define factor 1.5)
(define (scale! s k) (set-sample-x! s (* k (sample-x s))) s)
(define (sum-down n acc) (if (= n 0) acc (sum-down (- n 1) (+ acc n))))
(define (plus-half x) (+ x .5))          ; called directly, and as a value
(define always (make-sample 1. 2. 7))    ; x stays a flonum, y and tag do not stay what they are
(define (change-late! v) (set-sample-y! always v))
(define (swap-tag! s old new) (if (sample? s) (%record-cas! s 3 old new) #f))
(check 'field-flonum (sample-x (scale! (scale! always factor) 2)) 3.)
(check 'field-changes (list (sample-y always) (begin (change-late! 'late) (sample-y always))) '(2. late))
(check 'field-in-handler (try (lambda () (change-late! 5) (car (sample-y always))) (lambda (c) (change-late! 1e300) (* 2 (sample-y always)))) 2e300)
(check 'parameters (list (sum-down 4 0) (sum-down 2 .5) (plus-half 1) (map plus-half '(1 2.)) (trapped (lambda () (map plus-half '(a)))))
       '(10 3.5 1.5 (1.5 2.5) trapped))
(check 'field-fixnum (+ 1 (sample-tag always)) 8)
(check 'field-swapped (list (swap-tag! always (sample-tag always) 'new) (sample-tag always)) '(#t new))
;; The type of a record is known after a join and around a loop, and not if one way differs.
(define-record cell-pair left right)
(define (either n) (let ((c (if (< n 5) (make-cell-pair n 1) (make-cell-pair 1 n)))) (set-cell-pair-left! c 3) c))
(define (around n)
  (let loop ((i 0) (c (make-cell-pair 1 2)))
    (set-cell-pair-left! c (+ i (cell-pair-right c)))
    (if (< i n) (loop (+ i 1) (make-cell-pair i i)) (cell-pair-left c))))
(define (sometimes n)
  (let loop ((i 0) (c (make-cell-pair 1 2)))
    (if (cell-pair? c) (set-cell-pair-left! c i))
    (if (< i n) (loop (+ i 1) (if (= i 1) 'other (make-cell-pair i i))) c)))
(check 'records-joined (list (cell-pair-left (either 1)) (cell-pair-right (either 7)) (around 0) (around 3) (sometimes 2)) '(3 7 2 5 other))

;; Captured variables, results, and globals that change; also after a continuation is entered again.
(define-record body x v name)            ; x and v: raw doubles
(define total 0.)
(define (add-up! x) (set! total (+ total x)) total)
(define (average l) (/ (fold-left + 0. l) (length l)))
(define (scaled-by k) (lambda (b) (make-body (* k (body-x b)) (body-v b) (body-name b))))
(define double-it (scaled-by 2.))
(define (move! b dt) (set-body-x! b (+ (body-x b) (* dt (body-v b)))) b)
(define sun (make-body 0. 1.5 'sun))
(check 'raw-fields (body-x (double-it (move! (move! sun .5) .25))) 2.25)
(check 'raw-values (map (lambda (x) (body-x (move! (make-body x 0. 'x) 1.))) '(1e300 1e-300 0.1 -4.)) '(1e300 1e-300 0.1 -4.))
(check 'raw-zero (/ 1. (body-v (make-body 1. -0. 'zero))) (/ -1. 0.))
(check 'raw-nan (let ((x (body-x (make-body (- (/ 1. 0.) (/ 1. 0.)) 1. 'nan)))) (= x x)) #f)
(check 'raw-errors (list (trapped (lambda () (body-x 'a))) (trapped (lambda () (body-x always))) (trapped (lambda () (set-body-x! 'a 1.)))) '(trapped trapped trapped))
(check 'raw-shown (string-append (%brief sun 100) (%brief (move! (make-body 1e300 2. 'b) 0.) 100)) "#<body sun>#<body b>")
(define-record planet r)                 ; nothing but a raw double, and no name
(check 'raw-only (map (lambda (r) (%brief (make-planet r) 100)) '(1. 2.5)) '("#<planet r: 1.0>" "#<planet r: 2.5>"))
(check 'globals (begin (add-up! 1.) (add-up! .5) (list total (average '(1 2)))) '(1.5 1.5))

;; A continuation that is entered again finds other values in the same places.
(define again #f)
(define turns 0)
(define-record state step x)
(define s (make-state 0 1.))
(define (re-enter)
  (let ((x (call/cc (lambda (k) (set! again k) 1))))
    (set! turns (+ turns 1))
    (set-state-x! s (+ (state-x s) x))
    (cond ((= turns 1) (again 2.)) ((= turns 2) (again 3)) (else (list turns (state-x s))))))
(check 're-entered (re-enter) '(3 7.))

;; An error is still the same: stores that did happen, and those that did not.
(define-record account amount)
(define a (make-account 1.))
(define (deposit! x) (set-account-amount! a (+ (account-amount a) x)))
(check 'errors (list (trapped (lambda () (deposit! 'much))) (account-amount a) (begin (deposit! 1) (account-amount a))) '(trapped 1. 2.))
;; What is raised, and what is after something that never returns.
(define (fails x) (if (pair? x) (error "it is a pair" x)) (+ x 1.))
(define (always-fails n) (if (= n 0) (error "zero") (+ n (always-fails (- n 1)))))
(check 'no-return (list (fails 1) (trapped (lambda () (fails '(1)))) (trapped (lambda () (always-fails 3)))) '(2. trapped trapped))

;; Many records, moved by the collector: doubles that look like pointers and headers.
(define bits (map (lambda (i) (make-flonum (* i 7919) (+ (* i 65536) 1805))) (iota 40)))
(define (churn n l) (if (= n 0) l (churn (- n 1) (map (lambda (b) (make-body (body-x b) (body-v b) n)) l))))
(define churned (churn 3000 (map (lambda (x) (make-body x x 'start)) bits)))
(check 'collected (every (lambda (p) (let ((b (car p)) (x (cdr p))) (and (eqv? (body-x b) x) (eqv? (body-v b) x) (eq? (body-name b) 1)))) (map cons churned bits)) #t)

(display (if (= failures 0) "places: all good" "places: FAILED"))
(newline)
(if (> failures 0) (exit 1))
