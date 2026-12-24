;; Compiling R7RS programs: src/r7rs.scm in front of the passes of src/compile.scm.

;; Constants that contain strings, large numbers, ratios or cycles cannot be
;; static data. They become global variables, set when the program starts.
(define literal-items '())
(define literal-count 0)

(set! literal
  (lambda (x)
    (if (and (not (circular? x)) (static? x))
        (list 'quote x)
        (let ((name (string->symbol (string-append "literal:" (number->string literal-count)))))
          (set! literal-count (+ literal-count 1))
          (set! literal-items (cons (list 'define name (literal-code x)) literal-items))
          (list 'global name)))))

(define (static? x)
  (cond ((pair? x) (and (static? (car x)) (static? (cdr x))))
        ((vector? x) (every static? (vector->list x)))
        (else (not (record? x)))))

(define (literal-code x)
  (if (text? x)
      (list 'call '(global utf8->text) (list 'quote (text->utf8 x)))
      (let ((port (open-output-string)))
        (%print-datum x port #t (%find-labels x #t))
        (list 'call '(global %read-literal) (list 'quote (get-output-string port))))))

(define unbound-names '())
(set! warn-unbound
  (lambda (symbol)
    (when (not (memq symbol unbound-names))
      (set! unbound-names (cons symbol unbound-names))
      (warn "unbound variable:" symbol))))

(define (compile-r7rs-file path)          ; returns the IR
  (expand-r7rs-file path
    (lambda (library literals program exported)
      ;; Literals come with the library: they are there before the program starts.
      (compile-items (append library literals) (then-exit (set-uncaught program)) exported))))
(define (set-uncaught program) (cons '(set-global! %uncaught (global r7:uncaught)) program))

;; For a system that has the library already, see src/run.scm.
(define (compile-r7rs-program path)
  (expand-r7rs-file path
    (lambda (library literals program exported)
      (compile-module library (then-exit (append literals (set-uncaught program)))))))
(define (compile-r7rs-library) (compile-library-items (r7rs-library (expand-library))))

(define (r7rs-library-file name) (expand-file (string-append library-directory "r7rs/" name) #t))
(define (r7rs-library core)
  (let ((r7rs (r7rs-library-file "all.scm")))
    (append (separate-names core r7rs) r7rs)))

;; Give the parts of the program to f, as core language: the library, definitions of
;; literals, the program with its own libraries; and names needed at run time.
(define (expand-r7rs-file path f)
  (let* ((library (r7rs-library (expand-library)))
         (main (new-module "main:" #f)))
    (set! library-root (directory-of path))
    (set! source-file path)
    (let ((forms (read-source-file path #f)))
      ;; Without any import, everything is there.
      (if (not (any (lambda (x) (and (pair? x) (eq? (car x) 'import))) forms))
          (import! (map car r7rs-libraries) main))
      (let* ((items (expand-program forms main))
             (evaluator (if (uses-eval? items) (r7rs-library-file "eval.scm") '())))
        (f library
           (reverse literal-items)
           (append evaluator (reverse library-items) items)
           (if (null? evaluator) '() (standard-globals)))))))

;; Does the program, or a library it uses, refer to a procedure of lib/r7rs/eval.scm?
(define (uses-eval? items)
  (define names '(r7:eval r7:environment r7:interaction-environment r7:load r7:null-environment r7:scheme-report-environment))
  (define (refers? x)
    (core-any? (lambda (e) (and (pair? e) (eq? (car e) 'global) (memq (cadr e) names)))
               (if (eq? (car x) 'define) (caddr x) x)))
  (any refers? (append library-items items)))

;; All the globals that code made at run time by `eval` may refer to.
(define (standard-globals)
  (append r7rs-internal-names
          (map cdr r7rs-binary-versions)
          (delete-duplicates
           (append-map (lambda (l)
                         (append-map (lambda (e) (if (pair? (cdr e)) (list (cddr e)) '()))
                                     (table-ref library-exports (car l) '())))
                       (built-in-libraries)))))
