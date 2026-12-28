;;; Counted loops over vectors: the rounds that are certain to pass the tests of the loop and of its indices, without them.
;;;
;;; A loop such as (let loop ((i i)) (if (< i n) (begin (f64vector-set! r i (* x (f64vector-ref a i))) (loop (+ i 1))))) tests
;;; in each round whether to go on, whether another thread wants to run, and two indices. GCC cannot use vector instructions for
;;; that, nor see how simple it is. With ordinary vectors and strings there are no vector instructions to gain, but the tests cost
;;; as much. So we put before the loop:
;;;
;;;   1. The tests of the first round. If one fails, on to the loop as it is.
;;;   2. How many more rounds pass them? What is tested is the same in all rounds, or grows by a constant and has a limit.
;;;   3. That many rounds, but at most FAST_ROUNDS, with none of these tests. Then the loop as it is, or, after FAST_ROUNDS, again from 1.
;;;
;;; Other tests stay, as that an element is a number: if one fails, we do this round again in the loop as it is, and stay there. So
;;; in a round no such test may come after something has been stored.
;;;
;;; Whatever is special happens in the loop as it is: the last round, errors, interruptions. So nothing here must be complete, only
;;; safe. To test the range of an index once before a loop is an old idea: Gupta, "Optimizing array bound checks using flow
;;; analysis", 1993; Java's HotSpot also makes a loop without tests between two with them.
;;;
;;; `counted-loop' finds this for the usual way through one round, a list of steps without joins and branches. The result, or #f:
;;; (before body arguments), where `before' has
;;;     (let x S)       compute       (check TEMPLATE A ...)   if this C expression is false: to the loop as it is
;;;     (yes C) (no C)  the same for a condition
;;;     (limit A B step)              A < B, and in each round A grows by `step', or B falls by it
;;;     (room A)                      A can grow or fall for FAST_ROUNDS and stays a fixnum
;;; and `body' (let x S), (check ...), (yes C), and (put TEMPLATE A ...), a C statement.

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
  ;; What a variable does from round to round: 0 if it stays the same, n if it grows by the fixnum n (or falls, if n < 0), or #f.
  (define growth '())
  (define (know! x n) (set! growth (cons (cons x n) growth)))
  (define (growth-of a) (let ((e (and (record? a) (assq a growth)))) (if e (cdr e) 0)))
  (define (same? a) (eqv? (growth-of a) 0))
  (define (moves? a) (let ((n (growth-of a))) (and n (not (= n 0)))))
  (define (step-of p a)                    ; p is a in the next round
    (cond ((eq? a p) 0)
          ((not (record? a)) #f)
          (else (let ((s (any (lambda (step) (and (eq? (car step) 'let) (eq? (cadr step) a) (caddr step))) steps)))
                  (cond ((not (and s (pair? s) (pair? (cdr s)) (eq? (cadr s) p))) #f)
                        ((memq (car s) '(%wrap+ %fx+ +)) (small-count (caddr s)))
                        ((memq (car s) '(%wrap- %fx- -)) (let ((n (small-count (caddr s)))) (and n (- 0 n))))
                        (else #f))))))
  (define (small-count a) (and (not (record? a)) (eq? (car a) 'quote) (fixnum? (cadr a)) (< 0 (cadr a) 1000000) (cadr a)))
  (define (small n) (and n (< -1000000 n 1000000) n))
  (define before '()) (define body '()) (define elements 0) (define limits 0)
  (define after '())                       ; what the body does from the first store on
  (define late '())                        ; variables that get their values there
  (define stops? #f)                       ; may a round end in the body, before all is done?
  (define (before! step) (set! before (cons step before)) #t)
  ;; What a step of the body needs, may it fail, and does it read what may have been stored?
  (define (body! step operands fails? reads?)
    (if fails? (set! stops? #t))
    (cond ((not (or (and reads? (pair? after)) (any (lambda (a) (memq a late)) operands))) (set! body (cons step body)) #t)
          (fails? #f)
          (else (if (eq? (car step) 'let) (set! late (cons (cadr step) late))) (set! after (cons step after)) #t)))
  (define (store! step) (set! after (cons step after)) #t)
  (define (compute! x s fails? reads?) (know! x #f) (body! (list 'let x s) (if (atom? s) (list s) (cdr s)) fails? reads?))

  (define (limit! a b)                     ; a < b
    (let ((m (growth-of a)) (n (growth-of b)))
      (cond ((not (and m n)) #f)
            ((and (<= m 0) (>= n 0)) #t)
            ((and (> m 0) (= n 0)) (set! limits (+ limits 1)) (before! (list 'limit a b m)))
            ((and (= m 0) (< n 0)) (set! limits (+ limits 1)) (before! (list 'limit a b (- 0 n))))
            (else #f))))

  ;; An element: test the first one, and limit the index. Or, if the index is not of that kind, test each.
  (define (element! v i check length)      ; check: a template, or #f if the program has tested it
    (set! elements (+ elements 1))
    (cond ((and (same? v) (growth-of i))
           (or (not check)
               (begin
                 (before! (list 'check check v i))
                 (or (same? i)
                     (let ((n (new-var 'length))) (before! (list 'let n (list length v))) (and (limit! ''-1 i) (limit! i n)))))))
          (check (body! (list 'check check v i) (list v i) #t #f))
          (else #t)))
  (define (access op)                      ; (check length operation without a test)
    (case op
      ((f64vector-ref f64vector-set! %f64vector-store!) '("IS_DOUBLES($1) && INDEX_OK($1, $2)" %f64vector-length %f64-element))
      ((%f64vector-ref %f64vector-set!) '("(word)$2 < HEADER_COUNT_FIX(HEADER_OF($1))" %f64vector-length %f64-element))
      ((%f64-element %set-f64-element!) '(#f #f %f64-element))
      ((vector-ref vector-set!) '("IS_VECTOR($1) && INDEX_OK($1, $2)" %vector-length %element))
      ((%vector-ref %vector-set!) '("(word)$2 < HEADER_COUNT_FIX(HEADER_OF($1))" %vector-length %element))
      ((%element %set-element!) '(#f #f %element))
      ((byte-ref byte-set!) '("IS_STRING($1) && IS_FIXNUM($2) && (word)$2 < FIX(STRING_LENGTH($1))" %string-length %byte))
      ((%byte-ref %byte-set!) '("(word)$2 < FIX(STRING_LENGTH($1))" %string-length %byte))
      ((%byte %set-byte!) '(#f #f %byte))
      (else #f)))

  ;; What is the same in all rounds is computed before them. But if a round may end before it gets there, then perhaps none ever does; and
  ;; in code after (declare (not safe)) no test says that it must not. So here is one; or it stays where it is.
  ;;
  ;; An operand that is the same in all rounds, but is in memory: take it out of there before.
  (define (as-double a)
    (if (and (record? a) (not (flonum-var? a)) (same? a))
        (let ((d (new-var 'd))) (set-var-info! d #t) (before! (list 'check "IS_FLONUM($1)" a)) (before! (list 'let d a)) d)
        a))
  (define (compute-before! x s)            ; or not
    (define (it) (know! x 0) (before! (list 'let x s)))
    (let ((op (car s)))
      (cond ((assq op sure-kinds) => (lambda (e) (before! (list 'check (cdr e) (cadr s))) (it)))
            ((flonum-op? op) (know! x 0) (before! (list 'let x (cons op (map as-double (cdr s))))))
            ((not stops?) (it))
            ((memq op '(%fxquotient %fxremainder)) (if (small-count (caddr s)) (it) (compute! x s #f #f)))
            ((or (computes? op) (eq? op '%global) (op-flag? op 'test) (null? (cdr s)) (known-record? (cadr s))) (it))
            (else (compute! x s (not (op-flag? op 'pure)) #t)))))
  (define (known-record? a)                ; has the round tested that? Then before, as `a' is the same
    (any (lambda (step) (and (eq? (car step) 'yes) (pair? (cadr step)) (eq? (car (cadr step)) '%record?) (eq? (cadr (cadr step)) a))) before))

  (define (sum a b) (let ((m (growth-of a)) (n (growth-of b))) (small (and m n (+ m n)))))
  (define (difference a b) (let ((m (growth-of a)) (n (growth-of b))) (small (and m n (- m n)))))
  (define (product a b) (let ((n (growth-of a)) (k (small-count b))) (small (and n k (* k n)))))
  (define (computes? op)                   ; does it only depend on its operands, and need no memory but for a flonum?
    (or (assq op arithmetic-variants) (assq op generic-names) (assq op fixnum-ops) (flonum-op? op)
        (memq op '(%wrap+ %wrap- %wrap* wrap+ wrap- wrap* char->integer fixnum->flonum %fixnum->flonum %fxquotient %fxremainder
                   integer->char %char->integer %integer->char))))
  (define (unused s)                       ; nobody needs the value of s, but it may fail
    (let ((x (new-var 'unused)) (p (primitive (car s)))) (if (and p (eq? (primitive-result p) 'flo)) (set-var-info! x #t)) x))
  (define (let! x s)
    (let ((op (car s)) (args (cdr s)) (x (or x (unused s))))
      (define (index-step n s)
        (know! x n) (before! (list 'let x s)) (or (= n 0) (body! (list 'let x s) (cdr s) #f #f)))
      (define (fixnum-operation fits plain) (and (condition! (list fits (car args) (cadr args)) #t) (let! x (cons plain args))))
      (define (fails?) (not (and (op-flag? op 'pure) (without-check? op))))
      (cond
       ((> (words-of s) 0) #f)             ; nobody has tested for space
       ((access op) => (lambda (e)
                         (and (element! (car args) (cadr args) (car e) (cadr e))
                              (compute! x (cons (caddr e) args) (and (eq? (caddr e) '%f64-element) (not (flonum-var? x))) #t))))
       ((eq? op '%global) (compute-before! x s))
       ((not (computes? op))
        (and (every same? args) (or (op-flag? op 'pure) (op-flag? op 'fails)) (table-ref op-templates op #f) (not (op-flag? op 'reads)) (compute-before! x s)))
       ((every same? args) (compute-before! x s))
       ((and (eq? op '%fx+) (sum (car args) (cadr args))) (fixnum-operation '%fx-sum-fits? '%wrap+))
       ((and (eq? op '%fx-) (difference (car args) (cadr args))) (fixnum-operation '%fx-difference-fits? '%wrap-))
       ((and (eq? op '%fx*) (product (car args) (cadr args))) (fixnum-operation '%fx-product-fits? '%wrap*))
       ((and (memq op '(+ - *)) (not (flonum-var? x)) (not (any double-atom? args))
             ((case op ((+) sum) ((-) difference) (else product)) (car args) (cadr args)))
        (two-fixnums! args) (let! x (cons (cdr (assq op '((+ . %fx+) (- . %fx-) (* . %fx*)))) args)))
       ((and (eq? op '%wrap+) (sum (car args) (cadr args))) => (lambda (n) (index-step n s)))
       ((and (eq? op '%wrap-) (difference (car args) (cadr args))) => (lambda (n) (index-step n s)))
       ((and (eq? op '%wrap*) (product (car args) (cadr args))) => (lambda (n) (index-step n s)))
       ((flonum-op? op) (compute! x (cons op (map as-double args)) (not (flonum-var? x)) #f))
       ((and (memq op '(+ - * /)) (or (flonum-var? x) (any double-atom? args))) (compute! x (cons op (map as-double args)) #t #f))
       (else (compute! x s (fails?) #f)))))

  ;; Operations on any numbers: here only on two fixnums.
  (define (two-fixnums! args) (before! (list 'check "BOTH_FIXNUMS($1, $2)" (car args) (cadr args))))

  (define (condition! c yes?)
    (define (it) (before! (list (if yes? 'yes 'no) c)))
    (cond
     ((atom? c) (and (same? c) (it)))
     ((effect? c) #f)                      ; %record-cas!
     ;; What an element is decides: then the other way is often taken, and we come here in vain. (With such loops, ecraven's graphs
     ;; was 17% slower.) Only a test of its type, or whether a sum is a fixnum, is nearly always passed.
     ((not (every growth-of (cdr c))) (and yes? (or (assq (car c) type-tests) (assq (car c) fixnum-tests) (any (lambda (e) (eq? (cadr e) (car c))) fixnum-tests)) (body! (list 'yes c) (cdr c) #t #f)))
     ((and (not (any double-atom? (cdr c))) (assq (car c) fixnum-comparisons))
      => (lambda (e) (two-fixnums! (cdr c)) (condition! (cons (cdr e) (cdr c)) yes?)))
     ((not (without-check? (car c))) #f)
     ((every same? (cdr c)) (before! (list (if yes? 'yes 'no) (if (flonum-op? (car c)) (cons (car c) (map as-double (cdr c))) c))))
     (else
      (let* ((a (cadr c)) (b (and (pair? (cddr c)) (caddr c))))
        (define (below a b) (and (it) (limit! a b)))
        (define (room op) (and yes? (it) (let ((r (new-var 'most))) (before! (list 'let r (list op a b))) (before! (list 'room r)))))
        (case (car c)
          ((fixnum? flonum?) (it))         ; it stays what it is, thanks to `room'
          ((%fx<) (if yes? (below a b) (below b a)))
          ((%fx<=) (if yes? (below a b) (below b a)))
          ((%fx>) (if yes? (below b a) (below a b)))
          ((%fx>=) (if yes? (below b a) (below a b)))
          ((%index?) (and yes? (below a b) (limit! ''-1 a)))
          ((%fx= eq?) (and (not yes?) (let ((n (difference a b))) (and n (if (> n 0) (below a b) (below b a))))))
          ((%sum-fits? %fx-sum-fits?) (and (sum a b) (room '%wrap+)))
          ((%difference-fits? %fx-difference-fits?) (and (difference a b) (room '%wrap-)))
          ((%product-fits? %fx-product-fits?) (and (product a b) (room '%wrap*)))
          (else #f))))))

  (define (step! step)
    (case (car step)
      ((let) (let! (cadr step) (caddr step)))
      ((yes) (condition! (cadr step) #t))
      ((no) (condition! (cadr step) #f))
      (else
       (let* ((s (cadr step)) (op (car s)) (e (and (memq op stores) (access op))))
         (and e
              (let ((v (cadr s)) (i (caddr s)) (x (cadddr s)))
                (and (element! v i (car e) (cadr e))
                     (case (caddr e)
                       ((%f64-element)
                        (let ((test? (and (not (double-atom? x)) (eq? op 'f64vector-set!))))
                          (and (or (not test?) (and (record? x) (same? x)) (and (record? x) (body! (list 'check "IS_FLONUM($1)" x) (list x) #t #f)))
                               (store! (list 'put "SET_DOUBLE_ELEMENT($1, $2, #3)" v i (as-double x))))))
                       ((%byte)
                        (and (or (eq? op '%set-byte!) (body! (list 'check "BYTE_OK($1)" x) (list x) #t #f))
                             (store! (list 'put "BYTE_AT($1, $2) = (unsigned char)UNFIX($3)" v i x))))
                       (else
                        (if (and (record? x) (flonum-var? x))
                            (let ((w (new-var 'word)))      ; the flonum as a word, if it needs no object
                              (and (compute! w x #t #f) (store! (list 'put (if generational? "STORE_UNMARKED(ELEMENT_AT($1, $2), $3)" "STORE(ELEMENT_AT($1, $2), $3)") v i w))))
                            (store! (list 'put "STORE(ELEMENT_AT($1, $2), $3)" v i x))))))))))))

  (for-each (lambda (p a) (know! p (step-of p a))) params arguments)
  (and (every step! steps) (> elements 0) (> limits 0)
       (not (any (lambda (m) (and (not (flonum-var? (car m))) (double-atom? (cadr m)))) (map list params arguments)))
       (list (reverse before) (append (reverse body) (reverse after)) arguments)))
(define stores
  '(f64vector-set! %f64vector-store! %f64vector-set! %set-f64-element! vector-set! %vector-set! %set-element! byte-set! %byte-set! %set-byte!))
(define sure-kinds                       ; what these read, they read of an object of this kind
  '((%car . "IS_PAIR($1)") (%cdr . "IS_PAIR($1)") (%vector-length . "IS_VECTOR($1)") (%string-length . "IS_STRING($1)") (%f64vector-length . "IS_DOUBLES($1)")))
(define (without-check? op) (let ((e (table-ref op-templates op #f))) (and e (not (cadr e)))))

;; ---- In C ----------------------------------------------------------------------------------------------

;; After FAST_ROUNDS, if others want to run: `interrupted', a statement. `entered': the label of the loop as it is.
(define (emit-fast-rounds l params plan entered interrupted)
  (let ((fast (string-append (label-c l) "_fast")) (outer current-stop))
    (define (unless-true c) (emit "        if (!(" c ")) goto " entered ";\n"))
    (define (emit-step step)
      (case (car step)
        ((let) (emit-op (cadr step) (caddr step)))
        ((check) (unless-true (fill (cadr step) (cddr step))))
        ((yes) (unless-true (condition-c (cadr step))))
        ((no) (emit "        if (" (condition-c (cadr step)) ") goto " entered ";\n"))
        ((put) (emit "    " (fill (store-template (cadr step) (cddr step)) (cddr step)) ";\n"))
        ((room) (unless-true (string-append "ROOM_FOR_ROUNDS(" (atom-c (cadr step)) ")")))
        (else (emit "        LIMIT_ROUNDS(" (atom-c (cadr step)) ", " (atom-c (caddr step)) ", " (number->string (cadddr step)) ", " entered ");\n"))))
    (set! current-stop (string-append "goto " entered))      ; for operations that fail
    (emit "  " fast ": {\n        word rounds = FAST_ROUNDS;\n")
    (for-each emit-step (car plan))
    (emit "        for (word round = 0; round < rounds; round++) {\n")
    (for-each emit-step (cadr plan))
    (set! current-stop outer)
    (assign-parallel params (caddr plan))
    (emit "        }\n        if (rounds == FAST_ROUNDS) { if (NO_INTERRUPT) goto " fast "; " interrupted " }\n    }\n")))
