;; ,apropos and ,lib of the REPL: which names are there? For the core language; src/r7rs-apropos.scm has the rest for Scheme.
;;
;; The idea is Gambit's `apropos' (Marc Feeley and others): all global names that contain a text, by namespace. Here the groups are libraries, and those that
;; are not imported are searched, too.

(define (contains? symbol text) (and (string-search (symbol->string symbol) text) #t))
(define (sorted-names l) (sort (delete-duplicates l) (lambda (a b) (string<? (symbol->string a) (symbol->string b)))))

;; a, b, c in lines that are not too long
(define (print-names l)
  (define (line words) (print "  " (string-append* (reverse words))))
  (let loop ((l (sorted-names l)) (words '()) (width 0))
    (cond ((null? l) (if (pair? words) (line words)))
          (else
           (let* ((word (string-append (with-output-to-string (lambda () (write (car l)))) (if (null? (cdr l)) "" ", "))) (n (string-length word)))
             (if (and (pair? words) (> (+ width n) 76))
                 (begin (line words) (loop (cdr l) (list word) n))
                 (loop (cdr l) (cons word words) (+ width n))))))))

;; ((title . names) ...) of what can be used now, and of what could be imported: (title . names), too
(define (names-here)
  (define (public l) (filter (lambda (s) (not (or (string-prefix? "%" (symbol->string s)) (contains? s ":")))) l))        ; not map:clause1
  (list (cons "defined here" (map %without-prefix (map car definitions)))
        (cons "procedures and variables of the library" (public (append (names-of-library) (table-keys primitive-table))))
        (cons "macros of the library" (public (table-keys (car library-names))))))
;; Its macros are in library-names, but its procedures are not remembered: they only matter when something is compiled.
(define core-names-found #f)
(define (names-of-library) (if (not core-names-found) (set! core-names-found (defined-names (expand-core-library)))) core-names-found)
(define (names-elsewhere text) '())

(define (apropos text)
  (define some? #f)
  (define (show title groups)
    (let ((groups (filter (lambda (g) (pair? (cdr g))) (map (lambda (g) (cons (car g) (filter (lambda (s) (contains? s text)) (cdr g)))) groups))))
      (when (pair? groups)
        (if title (print title))
        (set! some? #t)
        (for-each (lambda (g) (print (car g) ":") (print-names (cdr g))) groups))))
  (show #f (names-here))
  (show "\nNot imported:" (names-elsewhere text))
  (if (not some?) (print "no name contains \"" text "\"")))
(define (show-apropos arguments)
  (define x (if (pair? arguments) (car arguments) ""))
  (apropos (cond ((string? x) x) ((symbol? x) (symbol->string x)) (else (with-output-to-string (lambda () (write x)))))))

;; ,lib "file.scm": what a module of the core exports
(define (show-library arguments)
  (define file (if (pair? arguments) (car arguments) #f))
  (cond ((not (string? file)) (print "in the core language: ,lib \"file.scm\" shows what a module exports; libraries, as (srfi 1), belong to Tower Scheme"))
        ((not (file-exists? file)) (print "there is no file " file))
        (else
         (let* ((port (open-input-file file)) (x (read port)))
           (close-input-port port)
           (if (and (pair? x) (eq? (car x) 'export))
               (begin (print file " exports:") (print-names (map (lambda (e) (if (pair? e) (last e) e)) (cdr x))))
               (print file " exports nothing: it does not begin with (export ...)"))))))
