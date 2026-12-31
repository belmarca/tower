;; Direct functions in C: the printer for what src/direct.scm has decided. See docs/DIRECT.md; the macros are in runtime/c/vm.h.

(define direct-names (make-table))       ; label -> named: the function
(define (named-direct label)
  (named-in direct-names label (lambda (label) (new-named (unique-name (string-append "d_" (c-name label))) #f))))
(define (direct-name label) (need! (named-direct label)))

;; `stopping' is a label behind what is inside of it, if anybody goes there. Then its variables are in scope.
(define current-stop #f)                 ; (label . used?), or #f when we are not in such a function; in a leaf: what to do
;; What f writes is operation s. If it can stop, src/direct.scm must have known that.
(define (emit-that x s f)
  (if (and stop-often? (pair? current-stop) (can-fail? x s)) (emit "    if (STOP_NOW) " (stop-c) ";\n"))
  (let ((before ways-out))
    (let ((result (f)))
      (if (not (or (= before ways-out) (can-fail? x s))) (error "compiler: this operation can stop a direct function:" s))
      result)))
(define ways-out 0)                      ; how many have been written
(define (stop-c)
  (set! ways-out (+ ways-out 1))
  (if (string? current-stop) current-stop
      (begin (set-cdr! current-stop #t) (string-append "goto " (car current-stop)))))
(define returned #f)                     ; the C variable with what the last call has returned
(define frame-words '())                 ; ((variable . C) ...): the words of flonums that are C doubles here, for frames
(define (frame-word-c a) (let ((e (assq a frame-words))) (if e (cdr e) (atom-c a))))
(define (stopping-c how)
  (define outer current-stop)
  (define (stop frame args pushed)
    (if (and (> (boxes (append frame args)) 0) (not (allocating? direct-label))) (error "compiler: a direct function stops with flonums, but it does not know where the heap ends:" direct-label))
    (let ((c (string-append "{ STACK_END(" (number->string (if pushed (length frame) 0)) ");" (if pushed (emitted (lambda () (emit-saved "PUSHED" (map atom-c frame)))) "") " word r_ = ")))
      (lambda (call) (string-append c call "; return " (result-c "r_") "; }"))))
  (set! current-stop #f)                 ; now flonums get boxes, if they need them
  (let ((c (match how
             (('at to frame self . args)
              ((stop frame args #t)
               (string-append "rt_stop(" (commas (cons* "sp" (segment-c to) (if self "self" "NOTHING") (number->string (length args)) (map atom-c args))) ")")))
             (('behind x to frame)
              ((stop '() '() #f)
               (string-append "rt_stop_returning(" (commas (cons* "sp" returned (segment-c to) (number->string (length frame)) (map frame-word-c frame))) ")"))))))
    (set! current-stop outer)
    c))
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

;; A call at the end is a jump, always. But GCC 16 calls itself without end (find_tail_calls) when there is a loop that calls nothing before a return, as in
;; some low-level procedures. If we call such, we do not insist: a callee that can lead back to us is not called then, see `direct-callee?', so space stays bounded.
(define (last-call-c) (if (calls-low? direct-label) "    return " "    GOTO "))

(define (emit-direct t)
  (case (car t)
    ((stopping)
     (let ((outer current-stop) (stop (cons (string-append "stop" (number->string (next-temporary))) #f)) (how (stopping-c (cadr t))))
       (set! current-stop stop)
       (before-more (lambda () (emit-direct (caddr t))))       ; nothing falls through to what is behind: the label comes between
       (if (cdr stop) (emit "  " (car stop) ":\n    " how ";\n"))
       (set! current-stop outer)))
    ((stop) (emit "    " (stop-c) ";\n"))
    ((let) (emit-that (cadr t) (caddr t) (lambda () (emit-op (cadr t) (caddr t)))) (emit-direct (cadddr t)))
    ((do)
     (let ((s (cadr t)))
       (case (car s)
         ((%stack-left) (emit "    if (!STACK_LEFT) " (stop-c) ";\n"))
         ((%heap-left) (emit "    if (!HEAP_LEFT(" (cadr s) ")) " (stop-c) ";\n"))
         ((%no-interrupt)                ; not between two rounds of a tiny loop
          (if (not (and (eq? (car (caddr t)) 'goto) (next-round? (cadr (caddr t))))) (emit "    if (!NO_INTERRUPT) " (stopping-c (cadr s)) ";\n")))
         (else (emit-that #f s (lambda () (emit-op #f s)))))
       (emit-direct (caddr t))))
    ((return) (emit "    return " (result-c (if (var? (cadr t)) (string-append "NOT_STOPPED(" (atom-c (cadr t)) ")") (atom-c (cadr t)))) ";\n"))
    ((if) (emit-arm (emit-that #f (cadr t) (lambda () (condition-c (cadr t)))) (lambda () (emit-direct (caddr t)))) (emit-direct (cadddr t)))
    ((rest) (emit (last-call-c) (rest-call-c "room" (map var-c (cdr t))) ";\n"))
    ((again)
     (if direct-rest (emit (last-call-c) (direct-call-c (list 'known direct-label) "room" (cdr t)) ";\n")
         (begin (assign-parallel direct-params (cdr t)) (set! start-used? #t) (emit "    goto start;\n"))))
    ((tail)                              ; what does not allocate never comes back to what does: so if this is no jump for C, it does no harm
     (let ((c (direct-call-c (cadr t) "room" (caddr t))))
       (if (eq? (allocating? direct-label) (allocating? (cadr (cadr t)))) (emit (last-call-c) c ";\n")
           (emit "    HP_IN_VM; return " (result-c c) ";\n"))))
    ((call)
     (match t
       ((_ x f args to frame rest . origin)
        (for-each (lambda (v)
                    (when (and (var? v) (flonum-var? v))
                      (let ((w (string-append "w" (number->string (next-temporary)))))
                        (emit "    word " w " = " (atom-c v) ";\n")
                        (set! frame-words (cons (cons v w) frame-words)))))
                  frame)
        (let ((r (if x (var-c x) (string-append "r" (number->string (next-temporary))))) (n (length frame)) (back (return-c to #f origin)))
          (let ((c (direct-call-c f (string-append "room - " (number->string (+ n 1)) " * sizeof(word)") args)))
            (cond ((allocating? (cadr f))
                   (let ((both (string-append "b" (number->string (next-temporary)))))
                     (emit "    value_and_hp " both " = " c "; word " r " = VALUE_OF(" both "); hp = HP_OF(" both ");\n")))
                  (else (emit (if (allocating? direct-label) "    HP_IN_VM; word " "    word ") r " = " c ";\n"))))
          (emit "    if (UNLIKELY(" r " == STOPPED)) { LATE_FRAME(" n ", " back ");")
          (emit-saved "SAVED" (map frame-word-c frame))
          (emit " return " (result-c "STOPPED") "; }\n")
          (set! returned r)
          (emit-direct rest)))))
    ((join) (emit-join (cadr t) (caddr t) (lambda () (emit-direct (list-ref t 4))) (lambda () (emit-direct (cadddr t)))))
    ((loop)
     (match t
       ((_ l params inits body rounds)
        (let ((entry (cons l #f)))
          (for-each (lambda (p a) (emit "    " (declare-c p) " = " (as-variable p a) ";\n")) params inits)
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

(define (emit-quick t)                   ; from `quick-ways', in a segment
  (case (car t)
    ((stop) (emit "    " (stop-c) ";\n"))
    ((let) (emit-op (cadr t) (caddr t)) (emit-quick (cadddr t)))
    ((if) (emit-arm (condition-c (cadr t)) (lambda () (emit-quick (caddr t)))) (emit-quick (cadddr t)))
    (else (emit "    RETURN(" (atom-c (cadr t)) ");\n"))))

;; The function for a procedure whose segments start with `segment`, which is called `entry`; and if this is not `name`, a
;; segment `name` that tries the function first, unless the call is a leaf.
(define (emit-direct-procedure name label entry segment params closure? body)
  (define args (append (if closure? '("self") '()) (map var-c params)))
  (define declaration (direct-declaration label (direct-name label) args))
  (define start (named-c entry))
  (define form (direct-form label params closure? segment body))
  (define split (split-direct form))
  (define (emit-body form)
    (set! direct-params params) (set! start-used? #f) (set! frame-words '())
    (let ((function (emitted (lambda () (emit-direct form)))))
      (emit "    " (if (allocating? label) "IN_DIRECT" "IN_DIRECT_NO_HP") ";\n" (if start-used? "  start:;\n" "") function)))
  (check-direct form)
  (set! direct-rest (and split (new-named (unique-name (string-append (direct-name label) "_rest")) #f)))
  (define-inline! (named-direct label) (string-append (if split "HEAD " "inline ") declaration)
    (comment-text label (map var-name params))
    (lambda () (need! entry) (emit-body (if split (car split) form))))
  (if split
      (define-inline! direct-rest (string-append "static inline " (direct-declaration label (named-c direct-rest) (append (if closure? '("self") '()) (map var-c (cadr split))))) "the rest"
        (lambda () (need! entry) (emit-body (cddr split)))))
  (set! direct-rest #f)
  (emit "\nextern " declaration ";\n")  ; other parts may have a copy, but the definition for all is here
  (when (not (eq? name start))
    (emit "\nSEGMENT(" name ") {\n")
    (enter-with params)
    (set! current-stop (list "recursive"))
    (emit-quick (quick-ways body))
    (set! current-stop #f)
    (emit "  recursive:\n    TRY_DIRECT" (if (allocating? label) "_HP(" "(") (direct-name label) "(" (commas (cons "room" (append (if (allocating? label) '("hp") '()) args))) "));\n")
    (emit-jump start "self" (map var-c params))
    (emit "}\n")))

;; ---- The library ----------------------------------------------------------------------------------------

;; The library is compiled apart. Programs call its direct functions as functions that GCC does not see: `functions-for-programs' in leaves.scm.
(define (direct-for-programs procs)
  (append-map (lambda (p) (if (and (direct-version (cadr p)) (table-has? linked-names (cadr p))) (list (list (cadr p) (direct-args-of (cadr p)) (allocating? (cadr p)))) '())) procs))
(define (note-library-direct! label args allocating?)
  (table-set! direct-table label 'library) (table-set! args-of-direct label args) (if allocating? (table-set! allocating label #t))
  (let ((name (named-direct label)))
    (set-named-foreign?! name #t)
    (set-named-declaration! name (string-append (direct-declaration label (named-c name) (map (lambda (i) "") (iota (- args (if allocating? 1 0))))) ";\n"))))

;; ---- Why not? ---------------------------------------------------------------------------------------------

;; With TOWER_CALLS in the environment, the C says for each procedure what keeps it from being direct, and for each frame which procedure is called;
;; tools/count-calls puts this together with how often each happens.
(define tell-calls? #f)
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
