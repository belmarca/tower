;; Direct versions of procedures: see docs/DIRECT.md.
;;
;; A procedure whose recursion is a tree, and simple enough, also becomes an ordinary C
;; function, which calls others with the calls of C. Such a function can stop at
;; any time: it goes back to C's caller, and so do all those that are waiting for it,
;; while each leaves the frame on our own stack that its segments would have
;; pushed. Then the segments go on.
;;
;; It stops for whatever is not simple: the space or the time is over, there is an
;; error, a flonum needs a box, a number is not a fixnum (src/exact.scm). The segment we would be in starts again, and does all
;; of this in the usual way. What has an effect must not be done again: so if the function may stop
;; behind an effect, the code from there on is a segment of its own, a `resumption', and the segments go on there.

;; ---- Which procedures? ------------------------------------------------------------------

(define direct-args 8)                   ; at most so many
(define args-in-registers 5)             ; besides the room on the stack
(define args-of-direct (make-table))     ; label -> how many, the closure included
(define (direct-args-of label) (table-ref args-of-direct label 0))
(define allocating (make-table))         ; label -> does it, or what it calls, allocate? Then the end of the heap is one more parameter, and result
(define (allocating? label) (table-ref allocating label #f))
(define direct-size 200)                 ; operations at most

;; Can operation s stop the function: because one of its tests fails, or for want of space? This must say yes for all operations for which the
;; back end writes a way out: `emit-that' looks at that.
(define (may-stop? s)
  (and (pair? s)
       (not (memq (car s) '(quote proc free self %global closure-set! cell-ref)))
       (or (> (operation-cost #f s) 0) (pair? (operation-check (car s))) (eq? (car s) 'global) (and (op-flag? (car s) 'fails) #t))))
(define (effect? s)
  (and (pair? s)
       (or (and (memq (car s) '(set-global! cell-set!)) #t)
           (let ((p (primitive (car s)))) (and p (not (primitive-flag? p 'pure)) (not (primitive-flag? p 'fails)))))))
(define (contains-effect? t)
  (some-part? (lambda (t) (case (car t) ((let) (effect? (caddr t))) ((do) (effect? (cadr t))) (else #f))) t))

;; Is this the procedure for what arithmetic hardly ever meets, integers of any size and ratios? We do
;; not call it, but stop. So for direct functions this is no call. Nor is eqv? of what is neither the same object
;; nor a flonum: %same-number? is where the library asks lib/exact.scm, %complex-arithmetic is for complex numbers.
;; %equal-further is where equal? of large data starts to remember what it has compared.
(define (exact-procedure? f) (rare-procedure? (called-name f)))
(define (rare-procedure? name) (or (memq name '(%same-number? %complex-arithmetic %equal-further)) (rare-operation? name)))
(define (exact-arithmetic? t)
  (some-part? (lambda (t) (case (car t) ((call) (exact-procedure? (caddr t))) ((tail) (exact-procedure? (cadr t))) (else #f))) t))
(define (as-double? v) (and v (flonum-var? v)))        ; there is no variable if nobody uses the result
(define (really-calls? t) (some-part? (lambda (t) (and (eq? (car t) 'call) (not (exact-procedure? (caddr t))))) t))

;; What only raises an error is not called, either.
(define (cold-callee? f)
  (and (pair? f) (eq? (car f) 'known) (memq (cadr f) '(%trap error raise r7:error r7:raise)) #t))
(define (stops-at? f) (or (exact-procedure? f) (cold-callee? f)))
;; In exact arithmetic, a flonum as a C double comes after a test for fixnums: there we stop, too. So a label with such a parameter is not reached.
(define (label-of-doubles! l params) (if (any as-double? params) (set! labels-of-doubles (cons l labels-of-doubles))))
(define labels-of-doubles '())
;; Is t, or what t starts with, not for a direct function? Then it stops.
(define (not-direct? t)
  (case (car t)
    ((let) (as-double? (cadr t)))
    ((call) (stops-at? (caddr t)))
    ((tail) (stops-at? (cadr t)))
    ((loop) (any as-double? (caddr t)))
    ((goto) (and (memq (cadr t) labels-of-doubles) #t))
    (else #f)))

;; Can this procedure be direct, if those are for which (direct? label) is true?
(define (can-be-direct? proc direct?)
  (define count 0)
  (define (callee? f) (and (pair? f) (eq? (car f) 'known) (direct? (cadr f))))
  (define (operation s)
    (set! count (+ count 1))
    ;; Those are for debuggers and profilers, which want to see segments.
    (not (and (pair? s) (or (memq (car s) '(%line %blame! %note-caller!)) (find-host-function (car s))))))
  (define (walk t)
    (case (if (not-direct? t) 'stop (car t))
      ((let) (and (operation (caddr t)) (walk (cadddr t))))
      ((do) (and (operation (cadr t)) (walk (caddr t))))
      ((call) (and (callee? (caddr t)) (walk (list-ref t 4))))
      ((tail) (and (callee? (cadr t))    ; a tail call finds only the place for arguments in memory that this function has got itself
                   (<= (direct-args-of (cadr (cadr t))) (max args-in-registers (direct-args-of (cadr proc))))))
      ((if) (and (operation (cadr t)) (walk (caddr t)) (walk (cadddr t))))
      ((join) (label-of-doubles! (cadr t) (caddr t)) (and (walk (list-ref t 4)) (or (any as-double? (caddr t)) (walk (cadddr t)))))
      ((loop) (walk (list-ref t 4)))
      ((return goto stop) #t)
      (else #f)))
  (set! labels-of-doubles '())
  (match proc
    ((_ label params rest? nfree body info)
     (and (not rest?)
          (<= (direct-args-of label) direct-args)
          ;; No flonums as C doubles: saving them may take a box. Exact arithmetic has them after its test
          ;; for fixnums, and there we stop.
          (or (null? (list-ref info 4)) (and (exact-arithmetic? body) (not (any as-double? params))))
          (walk body)
          (<= count direct-size)))))

;; The body of a procedure with a label at each place behind an effect where it may stop: (join resume () T (goto resume)). There T starts a segment of its own.
;; What T allocates is no reason if the test for it is before the effect: `decide-direct' asks at the first effect for all that comes on the way until the next label or call.
(define resumptions '())                 ; these labels, in this procedure
(define (with-resumptions body)
  ;; dirty: has there been an effect since the start of the segment? covered: is there a test for space before that?
  (define (walk t dirty covered)
    (define (rest t s) (walk t (or dirty (effect? s)) covered))
    (define (first-may-stop?)            ; the first thing in t
      (define (operation? s)
        (and (may-stop? s) (or (= (words-of s) 0) (not covered))))
      (or (not-direct? t)
          (case (car t) ((let) (operation? (caddr t))) ((do if) (operation? (cadr t))) (else #f))))
    (if (and dirty (first-may-stop?))
        (let ((l (new-label 'resume #f)))
          (set! resumptions (cons l resumptions))
          (list 'join l '() (walk t #f #t) (list 'goto l)))
        (case (car t)
          ((let) (node4 'let (cadr t) (caddr t) (rest (cadddr t) (caddr t)) (cddddr t)))
          ((do) (node3 'do (cadr t) (rest (caddr t) (cadr t)) (cdddr t)))
          ((if) (node4 'if (cadr t) (rest (caddr t) (cadr t)) (rest (cadddr t) (cadr t)) (cddddr t)))
          ((call) (node5 'call (cadr t) (caddr t) (cadddr t) (walk (list-ref t 4) #f #t) (cdr (cddddr t))))
          ((join)
           (label-of-doubles! (cadr t) (caddr t))
           (let* ((body (list-ref t 4)) (after-effect? (and (not (really-calls? body)) (or dirty (contains-effect? body)))))
             (list 'join (cadr t) (caddr t) (walk (cadddr t) after-effect? (not after-effect?)) (walk body dirty covered))))
          ((loop) (list 'loop (cadr t) (caddr t) (cadddr t) (walk (list-ref t 4) #f #t)))
          (else t))))
  (set! resumptions '()) (set! labels-of-doubles '())
  (walk body #f #t))

(define (called-by t) (case (car t) ((call) (caddr t)) ((tail) (cadr t)) (else #f)))       ; what t calls, or #f
(define (callee t)                       ; the label of the known procedure that t calls, or #f
  (let ((f (called-by t)))
    (and (pair? f) (eq? (car f) 'known) (cadr f))))

;; Does t, after a call for which (recursive? label) is true, make another one, or start a loop
;; over? If so there are many more calls than the stack is deep: this is where the calls of
;; C are faster. (A list copied by recursion gains nothing.)
(define (branches? t recursive?)
  (define loops '())
  (define (calls? t) (let ((label (callee t))) (and label (recursive? label))))
  (define (loop-of? l) (lambda (t) (and (eq? (car t) 'loop) (eq? (cadr t) l))))
  (define (again? after)
    (some-part? (lambda (t)
                  (or (calls? t)
                      (and (eq? (car t) 'goto) (memq (cadr t) loops) (not (some-part? (loop-of? (cadr t)) after)))))
                after))
  (some-part? (lambda (t) (if (eq? (car t) 'loop) (set! loops (cons (cadr t) loops))) #f) t)
  (some-part? (lambda (t)
                (case (car t)
                  ((call) (and (calls? t) (again? (list-ref t 4))))
                  ((join) (and (some-part? calls? (list-ref t 4)) (again? (cadddr t))))
                  (else #f)))
              t))

;; label -> 'entry if its first segment tries the direct version, 'inner if only other direct
;; functions call this, 'library if it is in the library, which is compiled apart. (A loop like memq gains nothing when segments call it.)
(define direct-table (make-table))
(define (direct-version label) (table-ref direct-table label #f))

;; All that can be, by giving up those that cannot until nothing changes. Of these,
;; those whose recursion branches, and what they call.
(define (find-direct-procedures! procs)
  (define able (make-table))             ; label -> the labels it calls, or #f
  (define (able? l) (table-ref able l #f))
  (define (reaches? from to)
    (define seen (make-table))
    (let visit ((l from))
      (or (eq? l to)
          (and (not (table-ref seen l #f))
               (begin (table-set! seen l #t) (any visit (or (able? l) '())))))))
  (define (choose! l)
    (if (and (able? l) (not (direct-version l)))
        (begin (table-set! direct-table l 'inner) (for-each choose! (able? l)))))
  (set! direct-table (make-table)) (set! args-of-direct (make-table)) (set! allocating (make-table))
  (set! procs (filter (lambda (p) (not (exact-procedure? (list 'known (cadr p))))) procs))
  (for-each (lambda (p)
              (define calls '())
              (some-part? (lambda (t) (if (and (callee t) (not (stops-at? (called-by t)))) (set! calls (cons (callee t) calls))) #f) (list-ref p 5))
              (table-set! able (cadr p) calls)
              (some-part? (lambda (t) (if (allocates-now? t) (table-set! allocating (cadr p) #t)) #f) (list-ref p 5)))
            procs)
  (for-each (lambda (e) (table-set! able (car e) '()) (apply note-library-direct! e)) (if for-module? (functions-of-library 'direct) '()))
  (let again ()
    (define new (filter (lambda (p) (and (not (allocating? (cadr p))) (any allocating? (able? (cadr p))))) procs))
    (for-each (lambda (p) (table-set! allocating (cadr p) #t)) new)
    (if (pair? new) (again)))
  (for-each (lambda (p) (table-set! args-of-direct (cadr p) (+ (length (caddr p)) (min 1 (list-ref p 4)) (if (allocating? (cadr p)) 1 0)))) procs)
  (let again ((l procs))
    (let ((rest (filter (lambda (p) (or (can-be-direct? p able?) (begin (table-set! able (cadr p) #f) #f))) l)))
      (if (< (length rest) (length l))
          (again rest)
          (for-each (lambda (p)
                      (if (branches? (list-ref p 5) (lambda (label) (reaches? label (cadr p))))
                          (begin (choose! (cadr p)) (table-set! direct-table (cadr p) 'entry)))
                      (if (and (divided?) (table-has? linked-names (cadr p))) (choose! (cadr p))))      ; for programs
                    rest)))))

;; The library is compiled apart. Programs call its direct functions as functions that GCC does not see: `functions-for-programs' in leaves.scm.
(define (direct-for-programs procs)
  (append-map (lambda (p) (if (and (direct-version (cadr p)) (table-has? linked-names (cadr p))) (list (list (cadr p) (direct-args-of (cadr p)) (allocating? (cadr p)))) '())) procs))
(define (note-library-direct! label args allocating?)
  (table-set! direct-table label 'library) (table-set! args-of-direct label args) (if allocating? (table-set! allocating label #t))
  (let ((name (named-direct label)))
    (set-named-foreign?! name #t)
    (set-named-declaration! name (string-append (direct-declaration label (named-c name) (map (lambda (i) "") (iota (- args (if allocating? 1 0))))) ";\n"))))

;; ---- Why not? ---------------------------------------------------------------------------------

;; With TOWER_CALLS in the environment, the C says for each procedure what keeps it from being direct, and for each frame which procedure is called;
;; tools/count-calls puts this together with how often each happens.
(define tell-calls? #f)
;; All reasons, as a list without duplicates: symbols, and (callee label) for each known procedure that it calls.
(define (direct-obstacles proc)
  (define found '())
  (define count 0)
  (define (note! reason) (if (not (member reason found)) (set! found (cons reason found))))
  (define exact? (exact-arithmetic? (list-ref proc 5)))
  (define (note-double! reason) (note! (if exact? 'exact-double reason)))       ; those of exact arithmetic stop
  (define (callee! f)
    (cond ((not (and (pair? f) (eq? (car f) 'known))) (note! 'unknown-call))
          (else (note! (list 'callee (cadr f))))))
  (define (double? v) (and (var? v) (flonum-var? v)))
  (define (walk t dirty)
    (define (operation x s)
      (set! count (+ count 1))
      (if (and (pair? s) (memq (car s) '(%record-cas! %record-word-cas!))) (note! 'cas))
      (if (and (pair? s) (memq (car s) '(%line %blame! %note-caller!))) (note! 'for-segments))
      (if (and (pair? s) (find-host-function (car s))) (note! 'host))
      (if (and dirty (may-stop? s)) (note! (if (> (operation-cost x s) 0) 'effect-then-allocation 'effect-then-test))))
    (case (car t)
      ((let) (if (as-double? (cadr t)) (note-double! 'double))
             (operation (cadr t) (caddr t)) (walk (cadddr t) (or dirty (effect? (caddr t)))))
      ((do) (operation #f (cadr t)) (walk (caddr t) (or dirty (effect? (cadr t)))))
      ((call) (if (exact-procedure? (caddr t)) (if dirty (note! 'effect-then-exact)) (callee! (caddr t)))
              (if (any double? (list-ref t 5)) (note-double! 'double-across-call))
              (if (any double? (cadddr t)) (note-double! 'double-argument))
              (walk (list-ref t 4) #f))
      ((tail) (cond ((or (exact-procedure? (cadr t)) (equal? (cadr t) '(known %trap))) (if dirty (note! 'effect-then-error)))
                    ((not (pair? (cadr t))) (note! 'unknown-tail-call))
                    (else (callee! (cadr t))))
              (if (any double? (caddr t)) (note-double! 'double-argument)))
      ((if) (operation #f (cadr t)) (walk (caddr t) dirty) (walk (cadddr t) dirty))
      ((join) (if (any as-double? (caddr t)) (note-double! 'double-at-join))
              (let ((body (list-ref t 4)))
                (walk body dirty)
                (walk (cadddr t) (and (not (really-calls? body)) (or dirty (contains-effect? body))))))
      ((loop) (if (any as-double? (caddr t)) (note-double! 'double-in-loop)) (walk (list-ref t 4) #f))
      ((return) (if (double? (cadr t)) (note-double! 'double-result)))
      ((goto) #t)
      (else (note! (car t)))))
  (match proc
    ((_ label params rest? nfree body info)
     (if rest? (note! 'rest))
     (if (> (+ (length params) (min nfree 1)) direct-args) (note! 'arguments))
     (if (any as-double? params) (note! 'double-parameter))
     (walk (annotate-live body) #f)
     (if (> count direct-size) (note! (list 'size count)))
     (if (exact-procedure? (list 'known label)) (note! 'exact))
     (reverse found))))
(define (tell-obstacles! proc)
  (when tell-calls?
    (emit "/*@ (procedure " (procedure-name (cadr proc)) " " (cond ((direct-version (cadr proc)) => symbol->string) (else "none"))
          (if (branches? (list-ref proc 5) (lambda (l) (eq? l (cadr proc)))) " branches" " -"))
    (for-each (lambda (o)
                (emit " " (cond ((symbol? o) (symbol->string o))
                                ((eq? (car o) 'size) (string-append "(size " (number->string (cadr o)) ")"))
                                (else (string-append "(callee " (procedure-name (cadr o)) ")")))))
              (direct-obstacles proc))
    (emit ") */\n")))

;; ---- Decided: the function as data -------------------------------------------------------------------------

;; The body of a direct function is a tail expression as in the IR, in which all that has to do with stopping stands there. A back end only writes it.
;;
;;   (stopping HOW T)                 what cannot be done in T stops the function: an operation that fails, a test below, (stop)
;;   (do (%stack-left) T)             is there space for frames, and has nobody interrupted? If not, stop
;;   (do (%heap-left n) T)            are there n words on the heap? If not, stop
;;   (do (%no-interrupt HOW) T)       has nobody interrupted?
;;   (stop)
;;   (call x F args SEGMENT (v ...) T . origin)    a call of C. If it stops, we leave the frame of SEGMENT with v ..., and stop, too
;;   (tail F args), (return a), (let x s T), (do s T), (if c T U), (join j (p ...) after body), (goto l a ...)    as usual
;;   (loop l (p ...) (a ...) body rounds)          rounds: so many copies of the body for each test
;;   (again a ...)                    the procedure calls itself last: a goto
;;
;; HOW it stops, that is, where the segments go on:
;;   (at SEGMENT (v ...) SELF a ...)  that segment is jumped to, with v ... in its frame, its closure (or #f) and arguments
;;   (behind x SEGMENT (v ...))       x is returned to it, with v ... in its frame

(define direct-label #f)                 ; the procedure we are in
(define direct-self #f)                  ; is it a closure?
(define direct-entry #f)                 ; its first segment
(define (direct-form label params closure? segment body)
  (set! direct-label label) (set! direct-self closure?) (set! direct-entry segment)
  (list 'stopping (cons* 'at segment '() closure? params) (decide-direct body #f #f #f)))
(define (stop-at-label l args) (cons* 'at (label-segment l) (label-info l) #f args))

;; The words that operation s allocates; and those of t before its next call or loop.
(define (words-of s)
  (if (pair? s)
      (case (car s) ((cons cell %open-pair) 2) ((%flcomplex) 3) ((closure) (closure-size s)) ((vector %record %record-with-flonums %ratio) (length s)) (else 0))
      0))
(define (allocates-now? t) (case (car t) ((let) (> (words-of (caddr t)) 0)) ((do) (> (words-of (cadr t)) 0)) (else #f)))
(define (allocates t)
  (case (car t)
    ((let) (+ (words-of (caddr t)) (allocates (cadddr t))))
    ((do) (+ (words-of (cadr t)) (allocates (caddr t))))
    ((if) (max (allocates (caddr t)) (allocates (cadddr t))))
    ((join) (allocates (list-ref t 4)))
    (else 0)))

;; t, decided.
;; tested?: there has been a test for space on the stack. That space stays ours until the function returns.
;; polled?: there has been such a test, which also notices interrupts, since the start of the loop we are in, if any. Every
;;   cycle needs one: it goes through a call, a loop or a tail call.
;; space?: there has been a test for space on the heap, since the last call or label.
;; Before an effect we make the tests that something after it needs, as then it is too late to stop.
(define (decide-direct t tested? polled? space?)
  (define (go t) (decide-direct t tested? polled? space?))
  (define (test-stack t) (if tested? t (list 'do '(%stack-left) t)))
  (define (poll how t) (if polled? t (list 'do (list '%no-interrupt how) t)))
  ;; x = s, then rest; both are t.
  (define (operation s rest rebuild)
    (let* ((effect? (effect? s)) (words (if space? 0 (allocates t))) (test? (and effect? (not tested?) (needs-stack? rest)))
           (allocates? (and (> words 0) (or effect? (> words (allocates rest)))))       ; the first, or before an effect: ask for all of them
           (new (rebuild (decide-direct rest (or tested? test?) (or polled? test?) (or space? allocates?))))
           (new (if allocates? (list 'do (list '%heap-left words) new) new)))
      (if test? (test-stack new) new)))
  (case (if (not-direct? t) 'stop (car t))
    ((stop) '(stop))
    ((let) (operation (caddr t) (cadddr t) (lambda (rest) (list 'let (cadr t) (caddr t) rest))))
    ((do) (operation (cadr t) (caddr t) (lambda (rest) (list 'do (cadr t) rest))))
    ((return) t)
    ((if) (let* ((yes (go (caddr t))) (no (go (cadddr t)))) (list 'if (cadr t) yes no)))
    ((tail)
     (if (and (eq? (callee t) direct-label) (not direct-self))
         (poll (cons* 'at direct-entry '() #f (caddr t)) (cons 'again (caddr t)))
         (test-stack (list 'tail (cadr t) (caddr t)))))
    ((call)
     (let* ((saved (list-ref t 5)) (back (return-segment t)))
       (test-stack (cons* 'call (cadr t) (caddr t) (cadddr t) back saved
                          (list 'stopping (list 'behind (cadr t) back saved) (decide-direct (list-ref t 4) #t (or polled? (not tested?)) #f))
                          (list-tail t 6)))))
    ((join)
     (match t
       ((_ (? (lambda (j) (memq j resumptions)) j) () after _)
        (know-label! j #f '() after)
        (let ((how (stop-at-label j '()))) (list 'stopping how (decide-direct after tested? polled? #f))))
       ((_ j (? (lambda (params) (any as-double? params))) _ body) (go body))       ; nobody gets there
       ((_ j params after body)
        (know-label! j #f params after)
        (let* ((called? (really-calls? body)) (test? (and (not tested?) (not called?) (contains-effect? body) (or (needs-stack? body) (needs-stack? after))))
               (tested? (or tested? test?)) (polled? (or polled? test?))
               (new (decide-direct body tested? polled? space?))
               ;; Never repeat a call: if there was one, a new segment starts here.
               (next (decide-direct after tested? polled? #f))
               (t (list 'join j params (if called? (list 'stopping (stop-at-label j params) next) next) new)))
          (if test? (list 'do '(%stack-left) t) t)))))
    ((loop)
     (match t
       ((_ l params inits body)
        (know-label! l #t params body)
        (let ((how (stop-at-label l params))) (list 'loop l params inits (list 'stopping how (decide-direct body tested? #f #f)) (rounds-for-test l params body rare?))))))
    ((goto)
     (if (car (cdr (assq (cadr t) label-code))) (poll (stop-at-label (cadr t) (cddr t)) t) t))))
;; May something in t, or where it goes, need the test for space on the stack?
(define (needs-stack? t)
  (some-part? (lambda (t) (case (car t) ((call tail) #t) ((goto) (not (car (cdr (or (assq (cadr t) label-code) '(#f #f)))))) (else #f))) t))

;; ---- Head and rest ------------------------------------------------------------------------------

;; Most calls in a recursion over a tree are for its leaves, and return at once. So the ways through a function that are short and call nothing become
;; a function of their own, the head, which is so small that C puts it into those that call it. It ends with a tail call of all the others: the rest.
;; Then those calls cost nothing.
;;
;;   (rest v ...)                     in a head: the tail call of the rest, whose parameters are these variables
(define head-size 12)                    ; operations at most
(define (decided-part? test? t)          ; as `some-part?'
  (define (some? t) (decided-part? test? t))
  (or (test? t)
      (case (car t)
        ((let) (some? (cadddr t)))
        ((stopping do) (some? (caddr t)))
        ((loop) (some? (list-ref t 4)))
        ((call) (some? (list-ref t 6)))
        ((if) (or (some? (caddr t)) (some? (cadddr t))))
        ((join) (or (some? (cadddr t)) (some? (list-ref t 4))))
        (else #f))))
(define (split-direct form)              ; -> (head (v ...) . rest), or #f if this is not worthwhile
  (define left head-size)
  (define rest #f)
  (define rest-call (list 'rest))        ; its arguments come later
  (define (operations t) (let ((n 0)) (decided-part? (lambda (t) (if (memq (car t) '(let do if)) (set! n (+ n 1))) #f) t) n))
  (define (count!) (set! left (- left 1)) (>= left 0))
  (define (calls? t) (decided-part? (lambda (t) (memq (car t) '(call tail again loop))) t))
  (define (short? t) (and (not (calls? t)) (< (operations t) left)))      ; then the head has it
  (define (keep! t) (set! left (- left (operations t))) t)
  (define (short-way? t) (and (short? t) (decided-part? (lambda (t) (eq? (car t) 'return)) t)))
  (define (ways? t)                      ; is there a short way out in t, before it calls something?
    (case (car t)
      ((stopping do) (ways? (caddr t)))
      ((let) (ways? (cadddr t)))
      ((if) (or (short-way? (caddr t)) (short-way? (cadddr t))))
      ((join) (or (short-way? (list-ref t 4)) (and (short? (list-ref t 4)) (ways? (cadddr t)))))
      (else #f)))
  (define (walk t how)                   ; the head of t; how: where it stops
    (define (cut) (set! rest (list 'stopping how t)) rest-call)
    (case (if (ways? t) (car t) 'none)
      ((stopping) (list 'stopping (cadr t) (walk (caddr t) (cadr t))))
      ((let) (if (count!) (list 'let (cadr t) (caddr t) (walk (cadddr t) how)) (cut)))
      ((do) (if (and (not (eq? (car (cadr t)) '%stack-left)) (count!)) (list 'do (cadr t) (walk (caddr t) how)) (cut)))
      ((if)
       (cond ((not (count!)) (cut))
             ((short? (caddr t)) (let* ((yes (keep! (caddr t))) (no (walk (cadddr t) how))) (list 'if (cadr t) yes no)))
             ((short? (cadddr t)) (let* ((no (keep! (cadddr t))) (yes (walk (caddr t) how))) (list 'if (cadr t) yes no)))
             (else (cut))))
      ((join)
       (match t
         ((_ j params after body)
          (if (short? body) (begin (keep! body) (list 'join j params (walk after how) body)) (cut)))))
      (else (cut))))
  (and (calls? form) (ways? form)
       (let ((head (walk form #f)))
         (and rest
              (let ((free (free-in-decided rest)))
                (and (<= (+ (length free) (if direct-self 1 0) (if (allocating? direct-label) 1 0)) args-in-registers)
                     (begin (set-cdr! rest-call free) (cons head (cons free rest)))))))))
(define (free-in-decided t)              ; its variables, but those bound in it; each is bound once
  (define used '())
  (define bound '())
  (define (use! x)
    (cond ((var? x) (if (not (memq x used)) (set! used (cons x used))))
          ((pair? x) (if (not (eq? (car x) 'quote)) (begin (use! (car x)) (use! (cdr x)))))))
  (define (bind! x) (set! bound (cons x bound)))
  (decided-part? (lambda (t)
                   (case (car t)
                     ((let) (bind! (cadr t)) (use! (caddr t)))
                     ((call) (bind! (cadr t)) (use! (caddr t)) (use! (cadddr t)) (use! (list-ref t 5)))
                     ((join) (for-each bind! (caddr t)))
                     ((loop) (for-each bind! (caddr t)) (use! (cadddr t)))
                     ((stopping do if return) (use! (cadr t)))
                     ((tail goto again) (use! (cdr t))))
                   #f)
                 t)
  (reverse (filter (lambda (x) (not (memq x bound))) used)))

;; ---- Their code ----------------------------------------------------------------------------

(define direct-names (make-table))       ; label -> named: the function
(define (named-direct label)
  (named-in direct-names label (lambda (label) (new-named (unique-name (string-append "d_" (c-name label))) #f))))
(define (direct-name label) (need! (named-direct label)))

;; `stopping' is a label behind what is inside of it, if anybody goes there. Then its variables are in scope.
(define current-stop #f)                 ; (label . used?), or #f when we are not in such a function; in a leaf: what to do
;; What f writes is operation s. If it can stop, the decisions above must have known that.
(define (emit-that s f)
  (if (and stop-often? (pair? current-stop) (may-stop? s)) (emit "    if (STOP_NOW) " (stop-c) ";\n"))
  (let ((before ways-out))
    (let ((result (f)))
      (if (not (or (= before ways-out) (may-stop? s))) (error "compiler: this operation can stop a direct function:" s))
      result)))
(define stop-often? #f)                  ; for tests: with TOWER_STOPS in the environment, each such operation also stops now and then. See STOP_NOW in vm.h
(define ways-out 0)                      ; how many have been written
(define (stop-c)
  (set! ways-out (+ ways-out 1))
  (if (string? current-stop) current-stop
      (begin (set-cdr! current-stop #t) (string-append "goto " (car current-stop)))))
(define returned #f)                     ; the C variable with what the last call has returned
(define (stopping-c how)
  (match how
    (('at to frame self . args)
     (string-append "{ STACK_END(" (number->string (length frame)) ");" (emitted (lambda () (emit-saved "PUSHED" (map atom-c frame)))) " return "
                    (result-c (string-append "rt_stop(" (commas (cons* "sp" (segment-c to) (if self "self" "NOTHING") (number->string (length args)) (map atom-c args))) ")")) "; }"))
    (('behind x to frame)
     (string-append "{ STACK_END(0); return "
                    (result-c (string-append "rt_stop_returning(" (commas (cons* "sp" returned (segment-c to) (number->string (length frame)) (map atom-c frame))) ")")) "; }"))))
(define (result-c c) (if (allocating? direct-label) (string-append "WITH_HP(" c ")") c))
(define (direct-call-c f room args)
  (string-append (direct-name (cadr f))
                 "(" (commas (cons room (append (if (allocating? (cadr f)) '("hp") '()) (if (pair? (cddr f)) (list (atom-c (caddr f))) '()) (map atom-c args)))) ")"))
(define (direct-declaration label name args)
  (string-append "DIRECT " (if (allocating? label) "value_and_hp " "word ") name
                 "(" (commas (cons "word room" (append (if (allocating? label) '("word *hp") '()) (map (lambda (a) (string-append "word " a)) args)))) ")"))
(define start-used? #f)                  ; does it call itself last? Then there is a label, `start`
(define direct-params '())

;; The function that is the rest of the one that we write, if it has one; `again' then starts with the head.
(define direct-rest #f)
(define (rest-call-c room args)
  (string-append (need! direct-rest) "(" (commas (cons room (append (if (allocating? direct-label) '("hp") '()) (if direct-self '("self") '()) args))) ")"))

(define (emit-direct t)
  (case (car t)
    ((stopping)
     (let ((outer current-stop) (stop (cons (string-append "stop" (number->string (next-temporary))) #f)) (how (stopping-c (cadr t))))
       (set! current-stop stop)
       (emit-direct (caddr t))
       (if (cdr stop) (emit "  " (car stop) ":\n    " how ";\n"))
       (set! current-stop outer)))
    ((stop) (emit "    " (stop-c) ";\n"))
    ((let) (emit-that (caddr t) (lambda () (emit-op (cadr t) (caddr t)))) (emit-direct (cadddr t)))
    ((do)
     (let ((s (cadr t)))
       (case (car s)
         ((%stack-left) (emit "    if (!STACK_LEFT) " (stop-c) ";\n"))
         ((%heap-left) (emit "    if (!HEAP_LEFT(" (cadr s) ")) " (stop-c) ";\n"))
         ((%no-interrupt)                ; not between two rounds of a tiny loop
          (if (not (and (eq? (car (caddr t)) 'goto) (next-round? (cadr (caddr t))))) (emit "    if (!NO_INTERRUPT) " (stopping-c (cadr s)) ";\n")))
         (else (emit-that s (lambda () (emit-op #f s)))))
       (emit-direct (caddr t))))
    ((return) (emit "    return " (result-c (if (var? (cadr t)) (string-append "NOT_STOPPED(" (atom-c (cadr t)) ")") (atom-c (cadr t)))) ";\n"))
    ((if) (emit-arm (emit-that (cadr t) (lambda () (condition-c (cadr t)))) (lambda () (emit-direct (caddr t)))) (emit-direct (cadddr t)))
    ((rest) (emit "    GOTO " (rest-call-c "room" (map var-c (cdr t))) ";\n"))
    ((again)
     (if direct-rest (emit "    GOTO " (direct-call-c (list 'known direct-label) "room" (cdr t)) ";\n")
         (begin (assign-parallel direct-params (cdr t)) (set! start-used? #t) (emit "    goto start;\n"))))
    ((tail)                              ; what does not allocate never comes back to what does: so if this is no jump for C, it does no harm
     (let ((c (direct-call-c (cadr t) "room" (caddr t))))
       (if (eq? (allocating? direct-label) (allocating? (cadr (cadr t)))) (emit "    GOTO " c ";\n")
           (emit "    HP_IN_VM; return " (result-c c) ";\n"))))
    ((call)
     (match t
       ((_ x f args to frame rest . origin)
        (let ((r (if x (var-c x) (string-append "r" (number->string (next-temporary))))) (n (length frame)) (back (return-c to #f origin)))
          (let ((c (direct-call-c f (string-append "room - " (number->string (+ n 1)) " * sizeof(word)") args)))
            (cond ((allocating? (cadr f))
                   (let ((both (string-append "b" (number->string (next-temporary)))))
                     (emit "    value_and_hp " both " = " c "; word " r " = VALUE_OF(" both "); hp = HP_OF(" both ");\n")))
                  (else (emit (if (allocating? direct-label) "    HP_IN_VM; word " "    word ") r " = " c ";\n"))))
          (emit "    if (UNLIKELY(" r " == STOPPED)) { LATE_FRAME(" n ", " back ");")
          (emit-saved "SAVED" (map atom-c frame))
          (emit " return " (result-c "STOPPED") "; }\n")
          (set! returned r)
          (emit-direct rest)))))
    ((join) (emit-join (cadr t) (caddr t) (lambda () (emit-direct (list-ref t 4))) (lambda () (emit-direct (cadddr t)))))
    ((loop)
     (match t
       ((_ l params inits body rounds)
        (let ((entry (cons l #f)))
          (for-each (lambda (p a) (emit "    " (declare-c p) " = " (atom-c a) ";\n")) params inits)
          (set! inline-labels (cons entry inline-labels))
          (emit "  " (label-c l) ":;\n")
          (emit-rounds l rounds (lambda () (emit-direct body)))
          (set! inline-labels (delete-entry entry inline-labels))))))
    ((goto)
     (let ((l (cadr t)))
       (when (not (comes-next? l (cddr t)))
         (set-cdr! (assq l inline-labels) #t)
         (assign-parallel (cadr (cdr (assq l label-code))) (cddr t))
         (emit "    goto " (if (car (cdr (assq l label-code))) (round-label l) (label-c l)) ";\n"))))))

;; The paths through t that return without a call, an effect or allocation, for a segment. Elsewhere
;; go to `recursive`. (equal? and hash are mostly called with leaves: these need no function.)
(define (emit-leaves t)
  (define (leaf? t)
    (case (car t)
      ((return) #t)
      ((let) (and (simple? (caddr t)) (leaf? (cadddr t))))
      ((if) (or (leaf? (caddr t)) (leaf? (cadddr t))))
      (else #f)))
  (define (simple? s) (and (not (effect? s)) (= (words-of s) 0)))
  (cond ((not (leaf? t)) (emit "    " (stop-c) ";\n"))
        ((eq? (car t) 'let) (emit-op (cadr t) (caddr t)) (emit-leaves (cadddr t)))
        ((eq? (car t) 'if)
         (emit-arm (condition-c (cadr t)) (lambda () (emit-leaves (caddr t)))) (emit-leaves (cadddr t)))
        (else (emit "    RETURN(" (atom-c (cadr t)) ");\n"))))

;; The function for a procedure whose segments start with `segment`, which is called `entry`; and if this is not `name`, a
;; segment `name` that tries the function first, unless the call is a leaf.
(define (emit-direct-procedure name label entry segment params closure? body)
  (define args (append (if closure? '("self") '()) (map var-c params)))
  (define declaration (direct-declaration label (direct-name label) args))
  (define start (named-c entry))
  (set! direct-params params) (set! start-used? #f)
  (define-inline! (named-direct label) (string-append "inline " declaration)
    (comment-text label (map var-name params))
    (lambda ()
      (need! entry)
      (let* ((form (direct-form label params closure? segment body)) (split (split-direct form)))
        (define (emit-body form)
          (let ((function (emitted (lambda () (emit-direct form)))))
            (emit "    " (if (allocating? label) "IN_DIRECT" "IN_DIRECT_NO_HP") ";\n" (if start-used? "  start:;\n" "") function)))
        (set! direct-rest (and split (new-named (unique-name (string-append (direct-name label) "_rest")) #f)))
        (if (not split) (emit-body form)
            (let ((args (append (if closure? '("self") '()) (map var-c (cadr split)))))
              (define-inline! direct-rest (string-append "static inline " (direct-declaration label (named-c direct-rest) args)) "the rest"
                (lambda () (emit-body (cddr split))))
              (emit-body (car split))))
        (set! direct-rest #f))))
  (emit "\nextern " declaration ";\n")  ; other parts may have a copy, but the definition for all is here
  (when (not (eq? name start))
    (emit "\nSEGMENT(" name ") {\n")
    (enter-with params)
    (set! current-stop (list "recursive"))
    (emit-leaves body)
    (set! current-stop #f)
    (emit "  recursive:\n    TRY_DIRECT" (if (allocating? label) "_HP(" "(") (direct-name label) "(" (commas (cons "room" (append (if (allocating? label) '("hp") '()) args))) "));\n")
    (emit-jump start "self" (map var-c params))
    (emit "}\n")))
