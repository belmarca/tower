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
  (if (and (not library?) (language-of path)) (expand-language-file path (language-of path))
      (expand-scheme-file path library?)))

;; A first line "#lang name" says that the rest is a program in another language, which
;; name.scm defines: with define-language, or as any macro that takes a text. As a whole:
;;     (include "name.scm") (name "the rest")
(define (language-of path)               ; or #f
  (let* ((port (open-input-file path)) (line (read-line port)))
    (close-input-port port)
    (and (string? line) (string-prefix? "#lang " line) (substring line 6 (string-length line)))))

(define (expand-language-file path language)
  (let* ((definition (expand-file (if (string-prefix? "/" language) (string-append language ".scm")
                                      (string-append (directory-of path) language ".scm"))
                                  #f))
         (text (read-file path))
         (form (list (string->symbol (file-name-of language))
                     (substring text (+ 6 (string-length language)) (string-length text))))
         (previous source-file))
    (set! source-file path)
    (set! source-lines (list (cons form 1)))
    (let ((program (expand-top form #f #f)))
      (set! source-file previous)
      (append definition program))))

(define (expand-scheme-file path library?)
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

(define (compile-file path)              ; returns the IR
  (let* ((library (expand-library))
         (program (expand-file path #f))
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
