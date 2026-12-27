;;; macros.scm -- the derived forms of the language, as macros.
;;;
;;; A macro is a procedure from forms to a form. This file is loaded twice: at
;;; compile time, where the macros run, and as part of the program, which needs
;;; the few helpers that expansions refer to (%append2, %list->vector). It
;;; depends on nothing but the core forms and the inline primitives, and each
;;; macro may be used as soon as it is defined: the order below matters.
;;;
;;; Macros are unhygienic. To limit accidents, temporaries are gensyms, and
;;; expansions refer only to core forms, primitives and names starting with `%'.
;;; Other procedures of the library are written (%library error): a program may
;;; have a variable of that name. This macro is for the seed; the compiler has a core
;;; form, and also sees to it that primitives and macros mean the library's.
(define-macro (%library name) name)

;;; ---------------------------------------------------------------- Helpers

(define (not x) (if x #f #t))

(define (%cadr l) (car (cdr l)))
(define (%cddr l) (cdr (cdr l)))
(define (%list . l) l)

;; Always a copy of a, also if b is (): R7RS says so, and Gambit's compiler sorts such a copy in place.
(define (%append2 a b)
  (let loop ((a a))
    (if (pair? a) (cons (car a) (loop (cdr a))) (if (null? a) b (%trap 'append a #f)))))

(define (%map1 f l)
  (if (pair? l)
      (let ((x (f (car l)))) (cons x (%map1 f (cdr l))))
      (if (null? l) '() (%trap 'map l #f))))

(define (%length l)
  (let loop ((l l) (n 0)) (if (pair? l) (loop (cdr l) (+ n 1)) n)))

(define (%list->vector l)
  (let ((v (make-vector (%length l) 0)))
    (let loop ((l l) (i 0))
      (if (pair? l)
          (begin (vector-set! v i (car l)) (loop (cdr l) (+ i 1)))
          v))))

(define (%vector->list v)
  (let loop ((i (- (vector-length v) 1)) (l '()))
    (if (< i 0) l (loop (- i 1) (cons (vector-ref v i) l)))))

;; The symbol whose name is the concatenation of a list of strings and symbols.
(define (%symbol . parts)
  (let ((names (%map1 (lambda (p) (if (symbol? p) (symbol-name p) p)) parts)))
    (let ((name (make-string (let loop ((l names) (n 0))
                               (if (pair? l) (loop (cdr l) (+ n (string-length (car l)))) n))
                             0)))
      (let loop ((l names) (at 0))
        (if (pair? l)
            (let ((n (string-length (car l))))
              (string-copy! name at (car l) 0 n)
              (loop (cdr l) (+ at n)))
            (string->symbol name))))))

;;; ---------------------------------------------------------------- gensym

(define %gensym-count 0)

;; A fresh uninterned symbol, named g1, g2... or with the given prefix (a
;; string or symbol). The numbering is deterministic, so that compiler output
;; is too.
(define (gensym . prefix)
  (set! %gensym-count (+ %gensym-count 1))
  (let ((prefix (if (pair? prefix)
                    (if (symbol? (car prefix)) (symbol-name (car prefix)) (car prefix))
                    "g")))
    (let ((start (string-length prefix)))
      ;; Recurse on the digits, most significant last; allocate at the bottom.
      (make-symbol
       (let digits ((n %gensym-count) (after 0))
         (let ((s (if (< n 10)
                      (let ((s (make-string (+ start 1 after) 0)))
                        (string-copy! s 0 prefix 0 start)
                        s)
                      (digits (quotient n 10) (+ after 1)))))
           (byte-set! s (- (string-length s) after 1) (+ 48 (remainder n 10)))
           s))))))

;;; ---------------------------------------------------------------- Conditionals

(define-macro (and . l)
  (if (null? l) #t
      (if (null? (cdr l)) (car l)
          (%list 'if (car l) (cons 'and (cdr l)) #f))))

(define-macro (or . l)
  (if (null? l) #f
      (if (null? (cdr l)) (car l)
          (let ((t (gensym)))
            (%list 'let (%list (%list t (car l)))
                   (%list 'if t t (cons 'or (cdr l))))))))

(define-macro (cond . clauses)
  (if (null? clauses)
      '(if #f #f)
      (let ((test (car (car clauses))) (body (cdr (car clauses))) (rest (cdr clauses)))
        (if (eq? test 'else)
            (cons 'begin body)
            (if (null? body)
                (%list 'or test (cons 'cond rest))
                (if (eq? (car body) '=>)
                    (let ((t (gensym)))
                      (%list 'let (%list (%list t test))
                             (%list 'if t (%list (%cadr body) t) (cons 'cond rest))))
                    (if (null? rest)
                        (%list 'if test (cons 'begin body))
                        (%list 'if test (cons 'begin body) (cons 'cond rest)))))))))

(define-macro (when test . body)
  (%list 'if test (cons 'begin body)))

(define-macro (unless test . body)
  (%list 'if test '(if #f #f) (cons 'begin body)))

;;; ---------------------------------------------------------------- Equality

;; Identical numbers, or the same object. Unlike =, tells 0. from -0., and nan
;; is equal to itself: what one wants for constants.
(define (eqv? a b)
  (cond ((eq? a b) #t)
        ((flonum? a)
         (and (flonum? b)
              (eq? (flonum-low a) (flonum-low b))
              (eq? (flonum-high a) (flonum-high b))))
        (else (%same-number? a b))))
(define (%same-number? a b) #f)         ; for exact numbers: see lib/exact.scm

;; Structural on pairs, vectors, strings and f64vectors. Loops on circular data.
(define (equal? a b)
  (cond ((eq? a b) #t)
        ((pair? a)
         (and (pair? b) (equal? (car a) (car b)) (equal? (cdr a) (cdr b))))
        ((string? a) (and (string? b) (string=? a b)))
        ((vector? a)
         (and (vector? b)
              (let ((n (vector-length a)))
                (and (= n (vector-length b))
                     (let loop ((i 0))
                       (or (= i n)
                           (and (equal? (vector-ref a i) (vector-ref b i)) (loop (+ i 1)))))))))
        ((f64vector? a)
         (and (f64vector? b)
              (let ((n (f64vector-length a)))
                (and (= n (f64vector-length b))
                     (let loop ((i 0)) (or (= i n) (and (eqv? (f64vector-ref a i) (f64vector-ref b i)) (loop (+ i 1)))))))))
        (else (eqv? a b))))

;;; ---------------------------------------------------------------- Quasiquote

;; Translate template x at nesting level `depth'. Subtemplates without unquotes
;; come back as (quote x) with the original x, which lets %qq-cons keep whole
;; constant parts constant.
(define (%qq x depth)
  (cond ((pair? x)
         (let ((head (car x)))
           (cond ((%qq-form? x 'unquote)
                  (if (= depth 1)
                      (%cadr x)
                      (%qq-cons x (%list 'quote head) (%qq (cdr x) (- depth 1)))))
                 ((%qq-form? x 'quasiquote)
                  (%qq-cons x (%list 'quote head) (%qq (cdr x) (+ depth 1))))
                 ((and (pair? head) (%qq-form? head 'unquote-splicing))
                  (let ((rest (%qq (cdr x) depth)))
                    (cond ((> depth 1)
                           (%qq-cons x
                                     (%qq-cons head ''unquote-splicing (%qq (cdr head) (- depth 1)))
                                     rest))
                          ((%qq-constant? rest '()) (%cadr head))
                          (else (%list '%append2 (%cadr head) rest)))))
                 (else (%qq-cons x (%qq head depth) (%qq (cdr x) depth))))))
        ((vector? x)
         (let ((l (%vector->list x)))
           (let ((q (%qq l depth)))
             (if (%qq-constant? q l) (%list 'quote x) (%list '%list->vector q)))))
        (else (%list 'quote x))))

;; Is x a two-element list (name _)?
(define (%qq-form? x name)
  (and (eq? (car x) name) (pair? (cdr x)) (null? (%cddr x))))

(define (%qq-constant? code x)
  (and (pair? code) (eq? (car code) 'quote) (eq? (%cadr code) x)))

(define (%qq-cons x head tail)
  (if (and (%qq-constant? head (car x)) (%qq-constant? tail (cdr x)))
      (%list 'quote x)
      (%list 'cons head tail)))

(define-macro (quasiquote x) (%qq x 1))

;;; ---------------------------------------------------------------- Binding and loops

(define-macro (let* bindings . body)
  (if (or (null? bindings) (null? (cdr bindings)))
      `(let ,bindings ,@body)
      `(let (,(car bindings)) (let* ,(cdr bindings) ,@body))))

;; (let-values (((x y . rest) expression) ...) body ...): the values of each expression, see
;; `values' in base.scm. In let*-values, expressions can use the variables before them.
(define-macro (let*-values bindings . body)
  (let loop ((l bindings))
    (if (pair? l)
        `((%library call-with-values) (lambda () ,(%cadr (car l))) (lambda ,(car (car l)) ,(loop (cdr l))))
        `(let () ,@body))))
(define-macro (let-values bindings . body)
  (define renamed '())                  ; ((variable new-name) ...)
  (define (rename formals)
    (cond ((pair? formals) (let ((first (rename (car formals)))) (cons first (rename (cdr formals)))))
          ((null? formals) '())
          (else (let ((new (gensym))) (set! renamed (cons (%list formals new) renamed)) new))))
  (if (or (null? bindings) (null? (cdr bindings)))
      `(let*-values ,bindings ,@body)
      (let ((bindings (%map1 (lambda (b) (%list (rename (car b)) (%cadr b))) bindings)))
        `(let*-values ,bindings (let ,renamed ,@body)))))

;; (do ((var init [step]) ...) (test result ...) body ...)
(define-macro (do specs end . body)
  (let ((loop (gensym "do")))
    `(let ,loop ,(%map1 (lambda (s) (%list (car s) (%cadr s))) specs)
       (if ,(car end)
           ,(if (null? (cdr end)) '(if #f #f) `(begin ,@(cdr end)))
           (begin
             ,@body
             (,loop ,@(%map1 (lambda (s) (if (null? (%cddr s)) (car s) (car (%cddr s)))) specs)))))))

;; A procedure that does something else for each number of arguments: the first clause that fits is taken.
;;     (define area (case-lambda ((side) (* side side)) ((a b) (* a b)) ((a b . more) ...)))
(define-macro (case-lambda . clauses) (cons '%case-lambda clauses))
;; For the seed. The compiler has a core form, with which each clause is as fast as a procedure of its own.
(define-macro (%case-lambda . clauses)
  (define (required p) (if (pair? p) (+ 1 (required (cdr p))) 0))
  (define (rest? p) (if (pair? p) (rest? (cdr p)) (not (null? p))))
  (let ((l (gensym)) (n (gensym)))
    `(lambda ,l
       (let ((,n (%length ,l)))
         (cond ,@(%map1 (lambda (c) `((,(if (rest? (car c)) '>= '=) ,n ,(required (car c))) (apply (lambda ,@c) ,l))) clauses)
               (else (%trap 'arity (vector 'case-lambda ',(%map1 car clauses) '() #f #f) ,n)))))))

(define-macro (while test . body)
  (let ((loop (gensym "while")))
    `(let ,loop () (if ,test (begin ,@body (,loop))))))

(define-macro (assert e)
  `(if ,e (if #f #f) ((%library error) "assertion failed:" ',e)))

;; What the compiler may rely on: docs/HINTS.md. (assume e ... ["message" irritant ...]), (the p e): the value of e, for which
;; p is true. These are tested, but not in code after (declare (not safe)), as in (unchecked body ...).
(define-macro (assume . l)
  (let* ((n (list-index string? l)) (tests (if n (list-head l n) l)) (rest (if n (list-tail l n) '(#f))))
    `(begin ,@(map (lambda (e) (list '%assume e (car rest) (cdr rest))) tests) (if #f #f))))
(define-macro (the p e) (list '%the p e))
(define-macro (unchecked . body) `(let () (declare (not safe)) ,@body))

;; The value of e; on standard error, how long that took. The form is that of Gambit and Chez Scheme.
(define-macro (time e) `((%library %timed) (lambda () ,e) (lambda () (write ',e stderr))))

;; Partial evaluation (docs/SPECIALIZE.md) changes how fast something is, not what it
;; does. So whoever does not know about it can do without. The compiler does not use the
;; first four macros: it has core forms of these names.
(define-macro (%specialized e) e)
(define-macro (%as-known e) e)
(define-macro (%as-unknown e) e)
(define-macro (%as-named name e) e)
(define-macro (specialized e) (list '%specialized e))
(define-macro (as-known e) (list '%as-known e))
(define-macro (as-unknown e) (list '%as-unknown e))
(define-macro (as-named name e) (list '%as-named name e))

;; (define-language name (read reader) (run interpreter)): name becomes a macro, such that
;;   (name "text" value ...)  is the interpreter applied to the program that the text is, and
;;                            the values. The text is read by the compiler, and what is left
;;                            of the interpreter after partial evaluation is compiled
;;   (name 'data value ...)   the same for a program that is data already
;;   (name e value ...)       if the text is known at run time only, then it is interpreted
;;   (name)                   a procedure that interprets texts, for the REPL: ,in name
;; Reader: a procedure, text -> data; read-program if there is none. Interpreter: any
;; expression. With (session make) as well, (make) is the interpreter of a REPL: it can
;; remember definitions. A file whose first line is "#lang name" is a program in the
;; language that name.scm defines.
(define-macro (define-language name . clauses)
  (define (clause key default)
    (let ((c (assq key clauses))) (if c (cadr c) default)))
  (let ((read (clause 'read '(%library read-program))) (run (clause 'run #f)) (session (clause 'session #f)))
    (if (not run) (error "define-language: there is no (run interpreter):" name))
    `(define-macro (,name . arguments)
       (if (null? arguments)
           '(let ((run ,(if session (list session) run))) (lambda (text) (run (,read text))))
           (%language-call ,read ',read ',run (car arguments) (cdr arguments))))))

;;; ---------------------------------------------------------------- Case

;; A test that variable v holds the constant d. eq? is enough for everything
;; that always fits in a word.
(define (%datum-test v d)
  (cond ((string? d) `(if (string? ,v) ((%library string=?) ,v ,d) #f))
        ((or (pair? d) (vector? d) (flonum? d)) `((%library equal?) ,v ',d))
        (else `(eq? ,v ',d))))

(define-macro (case e . clauses)
  (let ((v (gensym)))
    `(let ((,v ,e))
       (cond ,@(%map1 (lambda (c)
                        (if (eq? (car c) 'else)
                            c
                            `((or ,@(%map1 (lambda (d) (%datum-test v d)) (car c)))
                              ,@(if (null? (cdr c)) '((if #f #f)) (cdr c)))))
                      clauses)))))

;;; ---------------------------------------------------------------- Records

;; (define-record point x y) defines make-point point? point-x set-point-x! ...
;; The type descriptor is a record too: [#f name fields], bound to %type:point.
(define-macro (define-record name . fields)
  (let ((type (%symbol "%type:" name)))
    `(begin
       (define ,type (%record #f ',name ',fields))
       (define (,(%symbol "make-" name) ,@fields) (%record ,type ,@fields))
       (define (,(%symbol name "?") r) (%record? r ,type))
       ,@(let loop ((l fields) (i 1))
           (if (null? l)
               '()
               (let ((get (%symbol name "-" (car l)))
                     (set (%symbol "set-" name "-" (car l) "!")))
                 `((define (,get r)
                     (if (%record? r ,type) (%record-ref r ,i) (%trap ',get r #f)))
                   (define (,set r v)
                     (if (%record? r ,type) (%record-set! r ,i v) (%trap ',set r v)))
                   ,@(loop (cdr l) (+ i 1)))))))))

;;; ---------------------------------------------------------------- Pattern matching

;; (match e (pattern [(when test)] body ...) ...)
;;
;;   _  else            anything
;;   x                  anything, bound to x
;;   1 "s" #\c #t ()    that constant
;;   'd                 that datum
;;   (p . q)            a pair; hence also (p1 p2 ...)
;;   (? pred p ...)     a value satisfying pred, and matching every p
;;
;; This is the classic matrix algorithm (Wadler, in Peyton Jones 1987). A row is
;; a clause under translation: the patterns still to be matched, one per
;; variable in `vars'; the bindings collected so far; the clause body. We look
;; at the first column and split the rows into runs of the same kind. Within a
;; run of constants and pairs, rows can be grouped by constant, since these
;; exclude each other: a `match' on forms tests `pair?' once, takes the car
;; once, then compares it with each keyword in turn, like hand-written code.
;;
;; Every clause body appears once in the output. When a test fails control
;; goes to the next run. A failure continuation, `fail', is a vector
;; #(call uses): `call' is the form that invokes the continuation, (g12). With
;; several uses, the next run is bound as a thunk: (let ((g12 (lambda () ...)))
;; ...). All its calls are tail calls, so a compiler sees a join point. With
;; one use, the common case, we overwrite the call by the code itself.

(define-macro (match e . clauses)
  (let ((v (gensym)))
    `(let ((,v ,e))
       ,(%match-else
         (lambda (fail)
           (%match-rows (%list v)
                        (%map1 (lambda (c) (%match-row (%list (car c)) '() (cdr c))) clauses)
                        fail))
         (lambda () `((%library error) "match: no clause for" ,v))))))

(define (%match-row patterns bindings body) (cons patterns (cons bindings body)))
(define (%row-patterns row) (car row))
(define (%row-bindings row) (%cadr row))
(define (%row-body row) (%cddr row))

;; The code made by (first fail), which on failure continues with that of (next).
(define (%match-else first next)
  (let ((fail (vector (%list (gensym "fail")) 0)))
    (let ((code (first fail)) (call (vector-ref fail 0)) (uses (vector-ref fail 1)))
      (cond ((= uses 0) code)
            ((= uses 1)
             (set-cdr! call (%list (next)))
             (set-car! call 'begin)
             code)
            (else `(let ((,(car call) (lambda () ,(next)))) ,code))))))

(define (%fail! fail uses)
  (vector-set! fail 1 (+ uses (vector-ref fail 1)))
  (vector-ref fail 0))

(define (%match-rows vars rows fail)
  (cond ((null? rows) (%fail! fail 1))
        ((null? vars) (%match-body (car rows) (cdr rows) fail))
        (else
         (let ((kind (%pattern-kind (car (%row-patterns (car rows))))))
           (%split-run rows kind
             (lambda (run rest)
               (define (code fail)
                 (cond ((eq? kind 'any) (%match-any vars run fail))
                       ((eq? kind 'test) (%match-test vars (car run) fail))
                       (else (%match-constants vars run fail))))
               (if (null? rest)
                   (code fail)
                   (%match-else code (lambda () (%match-rows vars rest fail))))))))))

;; No column left: the first row matches. Later rows matter only if it has a
;; side condition. That is evaluated in the scope of the pattern variables, where
;; the code of the next rows must not be: hence we claim two uses, which forces
;; the continuation out of line.
(define (%match-body row rest fail)
  (define (guarded test body)
    (lambda (fail)
      `(let ,(%row-bindings row)
         (if ,test (let () ,@body) ,(%fail! fail 2)))))
  (let ((body (%row-body row)))
    (cond ((and (pair? (car body)) (pair? (cdr body)) (%named-when? (car (car body))))
           (let ((code (guarded (%cadr (car body)) (cdr body))))
             (if (null? rest)
                 (code fail)
                 (%match-else code (lambda () (%match-rows '() rest fail))))))
          ((and (null? (%row-bindings row)) (null? (cdr body))) (car body))
          (else `(let ,(%row-bindings row) ,@body)))))

;; If the program has defined `when', then this can be another symbol that looks the same.
(define (%named-when? x) (and (symbol? x) (string=? (symbol->string x) "when")))

(define (%pattern-kind p)
  (cond ((symbol? p) 'any)
        ((and (pair? p) (eq? (car p) '?)) 'test)
        (else 'constant)))

;; Split rows after the longest prefix of the given kind (one row for tests).
(define (%split-run rows kind k)
  (let loop ((run (%list (car rows))) (rest (cdr rows)))
    (if (and (pair? rest) (not (eq? kind 'test))
             (eq? kind (%pattern-kind (car (%row-patterns (car rest))))))
        (loop (cons (car rest) run) (cdr rest))
        (k (%reverse run) rest))))

(define (%reverse l)
  (let loop ((l l) (r '())) (if (pair? l) (loop (cdr l) (cons (car l) r)) r)))

(define (%wildcard? p) (or (eq? p '_) (eq? p 'else)))

;; Every pattern of the first column is a variable or a wildcard.
(define (%match-any vars rows fail)
  (%match-rows
   (cdr vars)
   (%map1 (lambda (row)
            (let ((p (car (%row-patterns row))) (bindings (%row-bindings row)))
              (%match-row (cdr (%row-patterns row))
                          (if (%wildcard? p) bindings (cons (%list p (car vars)) bindings))
                          (%row-body row))))
          rows)
   fail))

;; One row, starting with (? pred p ...): match every p against the same variable.
(define (%match-test vars row fail)
  (let ((p (car (%row-patterns row))) (v (car vars)))
    `(if (,(%cadr p) ,v)
         ,(%match-rows (%append2 (%map1 (lambda (p) v) (%cddr p)) (cdr vars))
                       (%list (%match-row (%append2 (%cddr p) (cdr (%row-patterns row)))
                                          (%row-bindings row)
                                          (%row-body row)))
                       fail)
         ,(%fail! fail 1))))

;; The first column holds constants and pairs only. Take the first row, gather
;; those that start with the same constant (or all the pairs), test for it, and
;; go on with the others in the else branch.
(define (%match-constants vars rows fail)
  (if (null? rows)
      (%fail! fail 1)
      (let ((v (car vars)) (first (car (%row-patterns (car rows)))))
        (define (same? row) (%same-constant? first (car (%row-patterns row))))
        (let ((group (%filter same? rows #t)) (others (%filter same? rows #f)))
          (if (%pair-pattern? first)
              `(if (pair? ,v)
                   ,(%match-pair v (cdr vars) group fail)
                   ,(%match-constants vars others fail))
              `(if ,(%datum-test v (%constant first))
                   ,(%match-rows
                     (cdr vars)
                     (%map1 (lambda (row)
                              (%match-row (cdr (%row-patterns row)) (%row-bindings row) (%row-body row)))
                            group)
                     fail)
                   ,(%match-constants vars others fail)))))))

;; All rows start with a pair pattern, and v is a pair: replace the column by
;; one for the car and one for the cdr. The car (cdr) is not even fetched if no
;; pattern looks at it.
(define (%match-pair v vars rows fail)
  (define (ignored? part)
    (null? (%filter (lambda (row) (%wildcard? (part (car (%row-patterns row))))) rows #f)))
  (let ((a (if (ignored? %car-pattern) #f (gensym "a")))
        (d (if (ignored? %cdr-pattern) #f (gensym "d"))))
    `(let (,@(if a `((,a (car ,v))) '()) ,@(if d `((,d (cdr ,v))) '()))
       ,(%match-rows
         `(,@(if a (%list a) '()) ,@(if d (%list d) '()) ,@vars)
         (%map1 (lambda (row)
                  (let ((p (car (%row-patterns row))))
                    (%match-row `(,@(if a (%list (%car-pattern p)) '())
                                  ,@(if d (%list (%cdr-pattern p)) '())
                                  ,@(cdr (%row-patterns row)))
                                (%row-bindings row)
                                (%row-body row))))
                rows)
         fail))))

;; The pattern '(a . b) is a pair pattern too: ('a . 'b).
(define (%quoted? p) (and (pair? p) (eq? (car p) 'quote)))
(define (%constant p) (if (%quoted? p) (%cadr p) p))
(define (%pair-pattern? p) (pair? (%constant p)))
(define (%car-pattern p) (if (%quoted? p) (%list 'quote (car (%cadr p))) (car p)))
(define (%cdr-pattern p) (if (%quoted? p) (%list 'quote (cdr (%cadr p))) (cdr p)))

;; Do two patterns match values of the same kind: pairs, or the same constant?
(define (%same-constant? p q)
  (if (or (%pair-pattern? p) (%pair-pattern? q))
      (and (%pair-pattern? p) (%pair-pattern? q))
      (equal? (%constant p) (%constant q))))

(define (%filter keep? l wanted)
  (cond ((null? l) '())
        ((eq? (keep? (car l)) wanted) (cons (car l) (%filter keep? (cdr l) wanted)))
        (else (%filter keep? (cdr l) wanted))))
