;; The definitions of Tower's own library, expanded when somebody asks for their values. docs/COMPILE-TIME.md, "The library on demand".
;;
;; A small program needs a third of the library or less.
;; So here a definition is an item as always, (define name value), but its value may be a `later': the place of its text. `item-value' and
;; `global-value' ask for the value; whoever only needs names does not. What this file has to know about a definition before that:
;;
;;   - its name. Only forms that start with (define name or (define (name wait: others, as define-record or a macro, are expanded at once;
;;   - whether somebody assigns it: we look for (set! name in the text. So a local variable that is assigned must not be called like a global one;
;;   - whether it finds variables by names that it computes, itself or through others: `finds-by-name';
;;   - that it is no case-lambda, whose clauses become definitions (`split-clauses').
;;
;; When all of the library is compiled, by each `make', `check-later' proves that this is so, and that the last definition first gives the same as the first
;; first. TOWER_WHOLE_LIBRARY=1: expand all at once; the C must be the same, says tests/compiler/on-demand.sh.

(define-record later thunk value names)  ; thunk: #f if the value is there. names: those that it had, before others with the same names took them

(define on-demand? #f)                   ; is this wanted? For a program that is compiled, not for the REPL, the debugger or a library
(define (on-demand-now?)
  (and on-demand? (not (or steps? open-calls? interactive? recorded? mark-line keep-all? count-tests? (environment-variable "TOWER_WHOLE_LIBRARY")))))
(define (with-library-on-demand thunk)
  (set! on-demand? #t) (set! those-that-wait '()) (set! library-redefined? #f)
  (let ((value (with-handler (lambda (c) (set! on-demand? #f) (raise c)) thunk)))
    (set! on-demand? #f)
    value))

(define (now x)                          ; the value of a definition
  (if (later? x)
      (begin
        (if (later-thunk x)
            (let ((thunk (later-thunk x)))
              (set-later-thunk! x #f)
              (set-later-value! x (thunk))))
        (later-value x))
      x))
(define (item-value i) (now (caddr i)))
(define (then-later x f) (make-later (lambda () (f (now x))) #f (later-names x)))

;; ---- The text of a file --------------------------------------------------------------------------------

;; A form starts where a line starts with a parenthesis.
(define (next-library-form text i)               ; at the start of a line, i or later; or #f
  (cond ((>= i (string-length text)) #f)
        ((eq? (byte-ref text i) 40) i)
        (else (let ((end (string-index text #\newline i))) (and end (next-library-form text (+ end 1)))))))
(define (lines-between text i end) (let loop ((i i) (n 0)) (let ((at (string-index text #\newline i))) (if (and at (< at end)) (loop (+ at 1) (+ n 1)) n))))

(define (end-of-name text i)
  (let loop ((i i)) (if (or (>= i (string-length text)) (memv (byte-ref text i) '(32 40 41 10 34 39 59))) i (loop (+ i 1)))))
;; The name that the form at i defines, if it can wait; else #f. split: where the next case-lambda is, or #f.
(define (waiting-name text i end split)
  (and (< (+ i 9) end) (string=? (substring text i (+ i 8)) "(define ")
       (let* ((start (if (eq? (byte-ref text (+ i 8)) 40) (+ i 9) (+ i 8))) (stop (end-of-name text start)))
         (and (> stop start)
              (let ((name (string->symbol (substring text start stop))))
                (and (not (and split (< split end))) (not (primitive name)) (not (find-low-procedure name)) (not (eq? name 'apply)) name))))))

(define assigned-in-library (make-table))     ; after (set! in the files of the library that we have read
(define (note-assigned-in-library! text)
  (let loop ((i 0))
    (let ((at (string-index text #\! i)))
      (when at
        (if (and (>= at 4) (< (+ at 2) (string-length text)) (string=? (substring text (- at 4) (+ at 2)) "(set! "))
            (table-set! assigned-in-library (string->symbol (substring text (+ at 2) (end-of-name text (+ at 2)))) #t))
        (loop (+ at 1))))))

;; The form at i, whose line has this number, expanded: a list of items.
(define (expand-at text path i line include)
  (let ((port (%make-input path #f text (string-length text))))
    (set-input-port-pos! port i)
    (set-input-port-line! port line)
    (set-input-port-line-start! port i)
    (set! source-lines '())
    (let ((form (read-with-positions port (lambda (pair line) (set! source-lines (cons (cons pair line) source-lines))))))
      (expand-top form #t include))))

(define (expand-library-text text path name include)     ; name: the source file, for messages and backtraces
  (let ((macros macro-table) (globals user-globals))
    (define (wait defined i line)
      (let ((l (make-later (lambda () (as-this-library macros globals name path (lambda () (caddr (car (expand-at text path i line include)))))) #f (list defined))))
        (set! those-that-wait (cons l those-that-wait))
        (list 'define defined l)))
    (let loop ((i (next-library-form text 0)) (seen 0) (line 1) (split (string-search text "case-lambda")) (items '()))
      (if (not i) (begin (set! source-lines '()) (append-map (lambda (l) l) (reverse items)))
          (let* ((line (+ line (lines-between text seen i))) (next (next-library-form text (+ i 1))) (end (or next (string-length text)))
                 (split (if (and split (< split i)) (string-search text "case-lambda" i) split)) (defined (waiting-name text i end split)))
            (loop next i line split
                  (cons (if defined (list (wait defined i line))
                            (begin (set! source-file name) (set! path-being-read path) (expand-at text path i line include)))
                        items)))))))

;; Our own front end for R7RS includes another part of the library as if that were its own, with primitives, and procedures in place of the core's, which
;; the core calls: it says (exact-library) before. Names of all other programs have a prefix.
(define those-that-wait '())             ; of this program, also if somebody has asked for them; () if the library was expanded at once
(define library-redefined? #f)
(define (nothing-waits!) (set! library-redefined? #t) (for-each now those-that-wait))

;; The macros and names of this library are for what waits in it. Whoever comes next, the library for R7RS or the program, gets a copy for its own:
;; it may define %length, or `when', in another way.
(define (leave-to-library!)
  (when (on-demand-now?) (set! macro-table (table-copy macro-table)) (set! user-globals (table-copy user-globals))))

;; What is being expanded now, perhaps of the program, waits meanwhile.
(define (as-this-library macros globals name path thunk)
  (let ((file source-file) (lines source-lines) (reading path-being-read) (around enclosing) (from expanded-from) (low? low-level?) (exact? %exact-syntax?))
    (let ((value (as-library (lambda ()
                   (set! macro-table macros) (set! user-globals globals)
                   (set! source-file name) (set! path-being-read path) (set! low-level? #f) (set! %exact-syntax? #f)
                   (with-declarations #f thunk)))))
      (set! source-file file) (set! source-lines lines) (set! path-being-read reading) (set! enclosing around) (set! expanded-from from) (set! low-level? low?)
      (set! %exact-syntax? exact?)
      value)))

;; ---- What must be true ----------------------------------------------------------------------------------

;; Those that find variables by names that they compute, or mention one that does.
(define finds-by-name
  '(export-library describe %global-procedure-name unadvise %original %renew-advice! %gen %gen-global-call %gen-global-tail-call %primitive-generator symbol-value
    set-symbol-value! %add-advice! %renew-all-advice! trace untrace %tracer eval-core %gen-all %gen-begin %gen-primitive advise))
(define (finds-by-name? x)               ; the value of a definition that waits
  (and (later? x) (any (lambda (n) (memq n finds-by-name)) (later-names x)) #t))
(define (original-names i) (if (later? (caddr i)) (later-names (caddr i)) (list (cadr i) (%without-prefix (cadr i)))))
(define (perhaps-assigned? i) (any (lambda (n) (table-has? assigned-in-library n)) (original-names i)))

(define (same-core? a b)                 ; but for the identity of variables, and of the symbols of `gensym'
  (define partner (make-table))
  (let same? ((a a) (b b))
    (define (known? v) (let ((w (table-ref partner (var-id v) #f))) (cond ((not w) (table-set! partner (var-id v) b) #t) ((eq? w b)) (else (set! different (list a b)) #f))))
    (cond ((and (pair? a) (pair? b)) (and (same? (car a) (car b)) (same? (cdr a) (cdr b))))
          ((and (symbol? a) (symbol? b)) (or (eq? a b) (same? (symbol->string (without-number a)) (symbol->string (without-number b)))))
          ((and (var? a) (var? b)) (and (same? (var-name a) (var-name b)) (known? a)))
          ((and (not (var? a)) (equal? a b)))
          (else (set! different (list a b)) #f))))
(define different #f)                    ; for the message

;; expand: makes the items of a whole library. Do we know the same without looking at the values?
(define (check-later expand)
  (define (names-of items) (defined-names items))
  (define (complain . l) (error (string-append "src/on-demand.scm: " (string-append* (map (lambda (x) (if (symbol? x) (string-append (symbol->string x) " ") x)) l)))))
  (define computed (make-table))         ; name -> does it find variables by name?
  (define assigned (make-table))
  (define (look x)                       ; does this expression?
    (core-any? (lambda (x)
                 (and (pair? x)
                      (case (car x)
                        ((set-global!) (table-set! assigned (cadr x) #t) (if (not (table-has? assigned-in-library (%without-prefix (cadr x)))) (complain "it is not seen that this is assigned: " (cadr x))) #f)
                        ((prim) (and (memq (cadr x) '(symbol-value set-symbol-value!)) (not (constant? (caddr x)))))
                        (else #f))))
               x))
  (define (mentions x)
    (let ((l '())) (let walk ((x x)) (when (pair? x) (if (eq? (car x) 'global) (set! l (cons (cadr x) l))) (for-each-core walk x))) l))
  (define macros macro-table)
  (define names user-globals)
  (define (fresh! f) (set! macro-table (table-copy macros)) (set! user-globals (table-copy names)) (let ((x (f))) (set! macro-table macros) (set! user-globals names) x))
  (let* ((waiting (fresh! (lambda () (with-library-on-demand expand)))) (quick (names-of waiting)) (items (fresh! expand)))
    (if (not (equal? quick (names-of items)))
        (complain "other definitions: " (or (any (lambda (n) (and (not (memq n (names-of items))) n)) quick) (any (lambda (n) (and (not (memq n quick)) n)) (names-of items)) "another order")))
    ;; The last first: so whatever a definition needs from those before and after it is seen to be the same whenever it is asked for.
    (for-each (lambda (w i) (if (not (same-core? (item-value w) (caddr i))) (complain "expanded later, this is another procedure: " (with-output-to-string (lambda () (write (list (cadr i) different)))))))
              (reverse waiting) (reverse items))
    (for-each (lambda (i) (if (look (caddr i)) (table-set! computed (cadr i) #t))) items)
    (let ((others (filter (lambda (i) (and (perhaps-assigned? i) (not (table-has? assigned (cadr i))))) items)))
      (if (pair? others) (complain "only local variables with these names are assigned, give them others: " (with-output-to-string (lambda () (write (map cadr others)))))))
    (let ((edges (map (lambda (i) (cons (cadr i) (mentions (caddr i)))) items)))
      (let again ()
        (let ((new (filter (lambda (e) (and (not (table-has? computed (car e))) (any (lambda (n) (table-has? computed n)) (cdr e)))) edges)))
          (when (pair? new) (for-each (lambda (e) (table-set! computed (car e) #t)) new) (again)))))
    (let ((names (delete-duplicates (map %without-prefix (table-keys computed)))))
      (for-each (lambda (n) (if (not (memq n finds-by-name)) (complain "finds-by-name should be " (with-output-to-string (lambda () (write names)))))) names))))
