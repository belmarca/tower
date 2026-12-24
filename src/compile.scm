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
      (set! source-file path)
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
       (if (or (not n) (memq name '(+ - * / = < > <= >= bitwise-and bitwise-or bitwise-xor))
               (string-prefix? "%fx" (symbol-name name)) (string-prefix? "%fl" (symbol-name name)))
           '()
           (let ((params (list-head '(a b c) n)))
             (expand-top (list 'define-wrapper (cons name params) (cons name params)) #t #f)))))
   primitive-list))

;; ---- Compiling --------------------------------------------------------------------------

;; A program containing the top-level form (export-library) keeps every library
;; procedure, to be found by name at run time: for programs that use `eval-core`.
(define (exports-library? items) (member '(call (global export-library)) items))

(define (core-library)
  (append (expand-file (string-append library-directory "all.scm") #t)
          (expand-file (string-append library-directory "eval.scm") #t)
          (expand-file (string-append library-directory "wrappers.scm") #t)
          (fixed-wrappers)))

(define (names-defined items) (map cadr (filter (lambda (i) (eq? (car i) 'define)) items)))

(define (compile-file path)              ; returns the IR
  (let* ((library (core-library)) (program (expand-file path #f)))
    (compile-items library program (if (exports-library? program) (names-defined library) '()))))

;; exported: names of globals to be kept and found by name at run time.
(define (compile-items library program exported)
  (for-each (lambda (n) (table-set! bound-globals n #t)) (names-defined library))
  (let* ((program (append program (list '(call (global exit) '0))))
         (items (optimize library program (cons '%trap exported)))
         (procs (lower-program items)))
    (cons 'program
          (cons (if (null? exported) '()
                    (append
                     (map (lambda (p) (cons (car p) (car p))) (filter (lambda (p) (runtime-procedure? (car p))) runtime-procedures))
                     (map (lambda (n) (cons n n))
                          (filter (lambda (n) (global-procedure? (global-info n))) exported))))
                (map improve procs)))))
