;; From source files to C: puts all the passes together.

(define library-directory "lib/")

;; ---- Reading files ---------------------------------------------------------------

(define (directory-of path)
  (let loop ((i (string-length path)))
    (cond ((= i 0) "")
          ((char=? (string-ref path (- i 1)) #\/) (substring path 0 i))
          (else (loop (- i 1))))))

(define (file-name-of path) (substring path (string-length (directory-of path)) (string-length path)))

;; Library files a program may include explicitly, so that it can also run on a
;; system that does not load the library by itself. For us, they are no news.
(define (library-file? path)
  (and (member (file-name-of path) '("all.scm" "eval.scm"))
       (string-suffix? "lib/" (directory-of path))))

;; The core forms of all top-level forms in the file.
(define (expand-file path library?)
  (let ((port (open-input-file path)) (directory (directory-of path)) (previous source-file))
    (define (include file library?)
      (let ((full (if (char=? (string-ref file 0) #\/) file (string-append directory file))))
        (if (and (not library?) (library-file? full)) '()
            (expand-file full library?))))
    (let loop ((items '()))
      (set! source-lines '())
      (set! source-file (if library? (string-append "lib/" (file-name-of path)) path))
      (let ((form (read-with-positions port
                    (lambda (pair line) (set! source-lines (cons (cons pair line) source-lines))))))
        (if (eof-object? form)
            (begin (close-input-port port)
                   (set! source-file previous)
                   (append-map (lambda (l) l) (reverse items)))
            (loop (cons (expand-top form library? include) items)))))))

;; Procedures for the primitives that take a fixed number of arguments.
(define (fixed-wrappers)
  (append-map
   (lambda (p)
     (let ((name (car p)) (n (cadr p)))
       (if (or (not n) (memq name '(+ - * %negate / = < > <= >= bitwise-and bitwise-or bitwise-xor))
               (string-prefix? "%fx" (symbol-name name)) (string-prefix? "%fl" (symbol-name name)))
           '()
           (let ((params (list-head '(a b c d) n)))
             (expand-top (list 'define-wrapper (cons name params) (cons name params)) #t #f)))))
   primitive-list))

;; ---- Two variables with one name ----------------------------------------------------------

;; When a program defines a name that the library defines too, it gets a variable
;; of its own, and the library goes on using the one it knows, under the name
;; lib:name. To change the library's variable, use set!. Names starting with %
;; belong to the system: defining one replaces it.
(define (separate-names library program)
  (let ((mine (make-table)))
    (for-each (lambda (n) (if (not (string-prefix? "%" (symbol-name n))) (table-set! mine n #t)))
              (defined-names program))
    (rename-globals library
                    (filter (lambda (n) (table-ref mine n #f)) (defined-names library))
                    "lib:")))

(define (defined-names items) (map cadr (filter (lambda (i) (eq? (car i) 'define)) items)))

(define (rename-globals items names prefix)
  (let ((new (make-table)))
    (for-each (lambda (n) (table-set! new n (string->symbol (string-append prefix (symbol->string n))))) names)
    (let ((new-name (lambda (n) (table-ref new n n))))
      (define (rename x)
        (match x
          (('global name) (list 'global (new-name name)))
          (('set-global! name e) (list 'set-global! (new-name name) (rename e)))
          (('define name e) (list 'define (new-name name) (rename e)))
          (_ (map-core rename x))))
      (if (null? names) items (map rename items)))))

;; ---- Compiling --------------------------------------------------------------------------

;; A program containing the top-level form (export-library) keeps every library
;; procedure, to be found by name at run time: for programs that use `eval-core`.
(define (exports-library? items) (member '(call (global export-library)) items))

;; With (hide-program), code evaluated or loaded later does not see the variables
;; defined after this form: a REPL whose users can call their procedures as they
;; like. What is defined before it is exported like the library. Returns the items
;; from there on, or #f.
(define (hidden-part items) (member '(call (global hide-program)) items))

(define (expand-library)
  (append (expand-file (string-append library-directory "all.scm") #t)
          (expand-file (string-append library-directory "eval.scm") #t)
          (expand-file (string-append library-directory "wrappers.scm") #t)
          (fixed-wrappers)))

;; Forget what we know about the global variables of the previous program.
(define (reset-globals! library)
  (set! globals (make-table))
  (set! global-variables (make-table))
  (set! bound-globals (make-table))
  (for-each (lambda (n) (table-set! bound-globals n #t)) (defined-names library)))

;; (name . label) for those of the names whose value is a known procedure.
(define (static-procedures names)
  (map (lambda (n) (cons n n)) (filter (lambda (n) (global-procedure? (global-info n))) names)))

;; Expand a program, and warn about variables that nobody defines, and calls with a
;; wrong number of arguments. library: its definitions, if we have them; known?: is
;; there a variable of this name in any case?
(define (expand-program-file path library known?)
  (set! global-uses '())
  (set! note-uses? #t)
  (let ((program (expand-file path #f)))
    (set! note-uses? #f)
    (check-uses program library known?)
    program))

(define warned '())                      ; names; one warning for each is enough
(define (check-uses program library known?)
  (define values (make-table))           ; global variable -> its value, or #f if it changes
  (define (define-all! items)
    (let ((new (make-table)))
      (for-each (lambda (i) (if (eq? (car i) 'define) (table-set! new (cadr i) (if (table-has? new (cadr i)) #f (caddr i))))) items)
      (table-for-each (lambda (name e) (if (not (table-has? values name)) (table-set! values name e))) new)))
  (define (assignments! x)
    (if (and (pair? x) (eq? (car x) 'set-global!)) (table-set! values (cadr x) #f))
    (for-each-core assignments! x))
  (define (warn-at use . l)
    (set! warned (cons (vector-ref use 0) warned))
    (write-string (string-append (place (vector-ref use 2) (vector-ref use 3) (vector-ref use 4)) ": warning: "
                                 (string-append* l) "\n") stderr))
  (define (check use)
    (let ((name (vector-ref use 0)) (nargs (vector-ref use 1)))
      (cond ((memq name warned))
            ((table-has? values name)
             (match (table-ref values name #f)
               (('lambda _ params rest? . _)
                (let ((n (- (length params) (if rest? 1 0))))
                  (if (and nargs (or (< nargs n) (and (not rest?) (> nargs n))))
                      (warn-at use (symbol->string name) " takes " (if rest? "at least " "") (number->string n)
                               (if (= n 1) " argument" " arguments") ", here it gets " (number->string nargs)))))
               (_ #f)))
            ((not (known? name)) (warn-at use "unbound variable: " (symbol->string name))))))
  (define-all! program)
  (define-all! library)
  (for-each (lambda (i) (assignments! (if (eq? (car i) 'define) (caddr i) i))) program)
  (for-each check (reverse global-uses)))

(define (built-in? name) (or (primitive name) (assq name runtime-procedures) (eq? name 'apply)))

(define (compile-file path)              ; returns the IR
  (let* ((library (expand-library))
         (program (expand-program-file path library built-in?))
         (hidden (hidden-part program))
         (public (if hidden (defined-names (list-head program (- (length program) (length hidden)))) '()))
         (export? (exports-library? program))
         (program (if hidden (rename-globals program (defined-names hidden) "program:") program))
         (library (separate-names library program)))
    (compile-items library program (append public (if export? (defined-names library) '())))))

;; exported: names of globals to be kept, and found by name at run time.
(define (compile-items library program exported)
  (reset-globals! library)
  (let* ((items (optimize library (append program (list '(call (global exit) '0))) (cons '%trap exported)))
         (procs (lower-program items)))
    (cons 'program
          (cons (if (null? exported)
                    '()
                    (append
                     (map (lambda (p) (cons (car p) (car p)))
                          (filter (lambda (p) (runtime-procedure? (car p))) runtime-procedures))
                     (static-procedures exported)))
                (map improve procs)))))

;; The IR of definitions to be loaded into this running system, which has the
;; library already. Its procedures can still be inlined in ours; after that they
;; are global variables like any other.
(define (compile-definitions program) (compile-module (expand-library) program))
(define (compile-module library program)
  (reset-globals! library)
  (let ((items (list-tail-from-end (optimize library program '()) (length program))))
    (for-each (lambda (n) (set-global-defs! (global-info n) 0)) (defined-names library))
    (let ((procs (lower-program items)))
      (cons 'program (cons (static-procedures (defined-names items)) (map improve procs))))))
(define (list-tail-from-end l n) (list-tail l (- (length l) n)))
