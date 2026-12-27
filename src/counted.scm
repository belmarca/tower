;;; Counted loops over raw doubles: the rounds that are certain to pass all tests, without them.
;;;
;;; A loop such as (let loop ((i i)) (if (< i n) (begin (f64vector-set! r i (* x (f64vector-ref a i))) (loop (+ i 1))))) tests
;;; in each round whether to go on, whether another thread wants to run, and two indices. GCC cannot use vector instructions for
;;; that, nor see how simple it is. So we put before the loop:
;;;
;;;   1. The tests of the first round. If one fails, on to the loop as it is.
;;;   2. How many more rounds pass them? What is tested is the same in all rounds, or grows by a constant and has a limit.
;;;   3. That many rounds, but at most FAST_ROUNDS, with no test at all. Then the loop as it is, or, after FAST_ROUNDS, again from 1.
;;;
;;; Whatever is special happens in the loop as it is: the last round, errors, interruptions. So nothing here must be complete, only
;;; safe. To test the range of an index once before a loop is an old idea: Gupta, "Optimizing array bound checks using flow
;;; analysis", 1993; Java's HotSpot also makes a loop without tests between two with them.
;;;
;;; `counted-loop' finds this for the usual way through one round, a list of steps without joins and branches. The result, or #f:
;;; (before body arguments), where `before' has
;;;     (let x S)       compute       (check TEMPLATE A ...)   if this C expression is false: to the loop as it is
;;;     (yes C) (no C)  the same for a condition
;;;     (limit A B step)              A < B, and A grows by `step' in each round
;;;     (room A)                      A can grow for FAST_ROUNDS and stays a fixnum
;;; and `body' (let x S) and (do S).

(define (counted-loop l params body)
  (let ((way (usual-round l body)))
    (and way (split-round params (car way) (reverse (cdr way))))))

;; The first way from the start of a round to the next one that has no call, no return and no other loop: (arguments step ...),
;; the last step first, or #f. Parameters of joins are replaced by what they stand for.
(define (usual-round l body)
  (define fuel 2000)                       ; joins may be reached in many ways
  (define (go t env joins steps)
    (define (atom a) (let ((e (and (record? a) (assq a env)))) (if e (cdr e) a)))
    (define (operation s) (if (atom? s) (atom s) (cons (car s) (map atom (cdr s)))))
    (set! fuel (- fuel 1))
    (and (> fuel 0)
         (case (car t)
           ((let) (let ((x (cadr t)) (s (operation (caddr t))) (rest (cadddr t)))
                    (if (atom? s) (go rest (cons (cons x s) env) joins steps) (go rest env joins (cons (list 'let x s) steps)))))
           ((do) (case (car (cadr t))
                   ((%line %blame!) (go (caddr t) env joins steps))
                   ((%test) #f)
                   (else (go (caddr t) env joins (cons (list 'do (operation (cadr t))) steps)))))
           ((if) (let ((c (operation (cadr t))))
                   (or (go (caddr t) env joins (cons (list 'yes c) steps)) (go (cadddr t) env joins (cons (list 'no c) steps)))))
           ((join) (match t ((_ j params after body) (go body env (cons (list j params after) joins) steps))))
           ((goto) (let ((args (map atom (cddr t))) (j (assq (cadr t) joins)))
                     (cond ((eq? (cadr t) l) (cons args steps))
                           (j (go (caddr j) (append (map cons (cadr j) args) env) joins steps))
                           (else #f))))
           (else #f))))
  (go body '() '() '()))

(define (split-round params arguments steps)
  ;; What a variable does from round to round: 0 if it stays the same, n if it grows by the fixnum n > 0, or #f.
  (define growth '())
  (define (know! x n) (set! growth (cons (cons x n) growth)))
  (define (growth-of a) (let ((e (and (record? a) (assq a growth)))) (if e (cdr e) 0)))
  (define (same? a) (eqv? (growth-of a) 0))
  (define (grows? a) (let ((n (growth-of a))) (and n (> n 0))))
  (define (step-of p a)                    ; p is a in the next round
    (cond ((eq? a p) 0)
          ((not (record? a)) #f)
          (else (let ((s (any (lambda (step) (and (eq? (car step) 'let) (eq? (cadr step) a) (caddr step))) steps)))
                  (and s (memq (car s) '(%wrap+ %fx+ +)) (eq? (cadr s) p) (small-count (caddr s)))))))
  (define (small-count a) (and (not (record? a)) (eq? (car a) 'quote) (fixnum? (cadr a)) (< 0 (cadr a) 1000000) (cadr a)))
  (define (small n) (and n (< n 1000000) n))
  (define before '()) (define body '()) (define doubles 0) (define limits 0)
  (define (before! step) (set! before (cons step before)) #t)
  (define (body! step) (set! body (cons step body)) #t)

  ;; An element of a vector of doubles: test the first one, and limit the index.
  (define (element! op v i others)
    (and (same? v) (growth-of i)
         (begin
           (set! doubles (+ doubles 1))
           (case op
             ((%f64-element %set-f64-element!) #t)       ; the program has tested it
             (else
              (before! (list 'check (if (memq op '(%f64vector-ref %f64vector-set!)) "(word)$2 < HEADER_COUNT_FIX(HEADER_OF($1))"
                                        "IS_DOUBLES($1) && INDEX_OK($1, $2)") v i))
              (if (grows? i)
                  (let ((n (new-var 'length)))
                    (before! (list 'let n (list '%f64vector-length v))) (limit! i n)))))
           #t)))
  (define (limit! a b) (set! limits (+ limits 1)) (before! (list 'limit a b (growth-of a))))

  ;; An operand that is the same in all rounds, but is in memory: take it out of there before.
  (define (as-double a)
    (if (and (record? a) (not (flonum-var? a)) (same? a))
        (let ((d (new-var 'd))) (set-var-info! d #t) (before! (list 'let d a)) d)
        a))

  (define (sum x a b) (let ((m (growth-of a)) (n (growth-of b))) (small (and m n (+ m n)))))
  (define (let! x s)
    (let ((op (car s)) (args (cdr s)))
      (define (index-step n s) (know! x n) (before! (list 'let x s)) (or (eqv? n 0) (body! (list 'let x s))))
      (define (varies) (know! x #f) (body! (list 'let x (if (flonum-op? op) (cons op (map as-double args)) s))))
      (define (fixnum-operation fits plain) (and (condition! (list fits (car args) (cadr args)) #t) (let! x (cons plain args))))
      (cond
       ((memq op '(f64vector-ref %f64vector-ref %f64-element))
        (and (element! op (car args) (cadr args) '()) (begin (know! x #f) (body! (list 'let x (cons '%f64-element args))))))
       ((eq? op '%fx+) (fixnum-operation '%fx-sum-fits? '%wrap+))
       ((eq? op '%fx-) (fixnum-operation '%fx-difference-fits? '%wrap-))
       ((eq? op '%fx*) (fixnum-operation '%fx-product-fits? '%wrap*))
       ((memq op '(+ - * /))               ; of any numbers: only if both are doubles already
        (cond ((every double-atom? args) (if (every same? args) (begin (know! x 0) (before! (list 'let x s))) (varies)))
              ((and (not (eq? op '/)) (two-fixnums! args)) (let! x (cons (cdr (assq op '((+ . %fx+) (- . %fx-) (* . %fx*)))) args)))
              (else #f)))
       ((not (and (op-flag? op 'pure) (without-check? op))) #f)
       ((every same? args) (index-step 0 s))
       ((and (eq? op '%wrap+) (sum x (car args) (cadr args))) => (lambda (n) (index-step n s)))
       ((and (eq? op '%wrap-) (growth-of (car args)) (same? (cadr args))) (index-step (growth-of (car args)) s))
       ((and (eq? op '%wrap*) (grows? (car args)) (small-count (cadr args)))
        => (lambda (k) (let ((n (small (* k (growth-of (car args)))))) (if n (index-step n s) (varies)))))
       ((op-flag? op 'reads) #f)
       (else (varies)))))

  ;; Operations on any numbers: here only on two fixnums.
  (define (two-fixnums! args)
    (and (every growth-of args) (not (any double-atom? args)) (before! (list 'check "BOTH_FIXNUMS($1, $2)" (car args) (cadr args)))))

  (define (condition! c yes?)
    (define (it) (before! (list (if yes? 'yes 'no) c)))
    (cond
     ((atom? c) (and (same? c) (it)))
     ((and (assq (car c) fixnum-comparisons) (not (every double-atom? (cdr c))))
      => (lambda (yes) (and (two-fixnums! (cdr c)) (condition! (cons (cdr (assq (car c) fixnum-comparisons)) (cdr c)) yes?))))
     ((not (without-check? (car c))) #f)
     ((every same? (cdr c)) (it))
     ((not (every growth-of (cdr c))) #f)
     (else
      (let* ((a (cadr c)) (b (and (pair? (cddr c)) (caddr c))))
        (define (below a b) (and (grows? a) (same? b) (it) (limit! a b)))
        (define (room op) (and yes? (it) (let ((r (new-var 'most))) (before! (list 'let r (list op a b))) (before! (list 'room r)))))
        (case (car c)
          ((fixnum? flonum?) (it))         ; it stays what it is, thanks to `room'
          ((%fx<) (if yes? (below a b) (below b a)))
          ((%fx<=) (if yes? (below a b) (below b a)))
          ((%fx>) (if yes? (below b a) (below a b)))
          ((%fx>=) (if yes? (below b a) (below a b)))
          ((%index?) (and yes? (below a b)))
          ((%fx= eq?) (and (not yes?) (if (grows? a) (below a b) (below b a))))
          ((%sum-fits? %fx-sum-fits?) (room '%wrap+))
          ((%difference-fits? %fx-difference-fits?) (and (same? b) (room '%wrap-)))
          ((%product-fits? %fx-product-fits?) (and (grows? a) (small-count b) (room '%wrap*)))
          (else #f))))))

  (define (step! step)
    (case (car step)
      ((let) (let! (cadr step) (caddr step)))
      ((yes) (condition! (cadr step) #t))
      ((no) (condition! (cadr step) #f))
      (else
       (let* ((s (cadr step)) (op (car s)))
         (and (memq op '(f64vector-set! %f64vector-store! %f64vector-set! %set-f64-element!))
              (let ((v (cadr s)) (i (caddr s)) (x (cadddr s)))
                (and (or (double-atom? x) (and (same? x) (not (eq? op 'f64vector-set!))))
                     (element! op v i '())
                     (body! (list 'do (list '%set-f64-element! v i (as-double x)))))))))))

  (for-each (lambda (p a) (know! p (step-of p a))) params arguments)
  (and (every step! steps) (> doubles 0) (> limits 0)
       (not (any (lambda (step) (and (eq? (car step) 'let) (> (operation-cost (cadr step) (caddr step)) 0))) (append before body)))
       (not (any (lambda (m) (and (not (flonum-var? (car m))) (double-atom? (cadr m)))) (map list params arguments)))
       (list (reverse before) (reverse body) arguments)))
(define fixnum-comparisons '((= . %fx=) (< . %fx<) (> . %fx>) (<= . %fx<=) (>= . %fx>=)))
(define (without-check? op) (let ((e (table-ref op-templates op #f))) (and e (not (cadr e)))))

;; ---- In C ----------------------------------------------------------------------------------------------

;; After FAST_ROUNDS, if others want to run: `interrupted', a statement. `entered': the label of the loop as it is.
(define (emit-fast-rounds l params plan entered interrupted)
  (let ((fast (string-append (label-c l) "_fast")))
    (define (unless-true c) (emit "        if (!(" c ")) goto " entered ";\n"))
    (emit "  " fast ": {\n        word rounds = FAST_ROUNDS;\n")
    (for-each
     (lambda (step)
       (case (car step)
         ((let) (emit-op (cadr step) (caddr step)))
         ((check) (unless-true (fill (cadr step) (cddr step))))
         ((yes) (unless-true (condition-c (cadr step))))
         ((no) (emit "        if (" (condition-c (cadr step)) ") goto " entered ";\n"))
         ((room) (unless-true (string-append "ROOM_FOR_ROUNDS(" (atom-c (cadr step)) ")")))
         (else (emit "        LIMIT_ROUNDS(" (atom-c (cadr step)) ", " (atom-c (caddr step)) ", " (number->string (cadddr step)) ", " entered ");\n"))))
     (car plan))
    (emit "        for (word round = 0; round < rounds; round++) {\n")
    (for-each (lambda (step) (if (eq? (car step) 'let) (emit-op (cadr step) (caddr step)) (emit-op #f (cadr step)))) (cadr plan))
    (assign-parallel params (caddr plan))
    (emit "        }\n        if (rounds == FAST_ROUNDS) { if (NO_INTERRUPT) goto " fast "; " interrupted " }\n    }\n")))
