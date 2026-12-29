;; (tower host): the forms of src/host.scm in R7RS programs. docs/HOST.md is the manual.
;;
;; A form is stripped and given to host.scm. In what comes back, a plain symbol is one of ours, and gets the scopes
;; of a name that a macro inserts; the names of the program went through `theirs'. Bytes are bytevectors here, which
;; are the core's strings. The strings of R7RS are converted, on the way in and out.
;;
;; Not part of programs that contain `eval': there is no C compiler for them.

(define host-forms '(define-host define-host-constant define-host-type define-host-struct define-for-host host-declare host-link))
(define host-procedures '(host-value? host-address host-release! host-released? js-error-object))

(define their-identifiers '())           ; ((symbol . identifier) ...) of the form being expanded, that of what it defines first
(define current-host-form #f)

(set! theirs
  (lambda (name)
    (cond ((null? their-identifiers) name)
          ((assq name their-identifiers) => cdr)
          (else (make-stx name (scopes-of (cdar their-identifiers) '()))))))
(set! host-text (lambda (x) (cond ((text? x) (text->utf8 x)) ((string? x) x) (else #f))))
(set! host-place (lambda (body) (place-of (list body current-host-form))))
(set! host-error (lambda (message form) (r7rs-error message (if (place-among (list form)) form (at-place-of current-host-form form)))))

;; expand: given a stripped form, without its first word. identifiers: of the form, those that the program gives; the first is
;; that of what is defined. rest: how many parts at its end are left as they are, given the stripped form.
(define (define-host-form name expand identifiers rest)
  (define-r7rs-macro name
    (lambda (x)
      (check-form (list? x) x)
      (if (> current-phase 0) (r7rs-error "host code exists only at run time:" x))
      (let* ((outside (list their-identifiers current-host-form)) (form (strip (cdr x))) (n (- (length form) (rest form)))
             (form (append (list-head form n) (list-tail (cdr x) n))))
        (set! their-identifiers (map (lambda (id) (cons (bare id) id)) (filter identifier? (identifiers x))))
        (set! current-host-form x)
        (let ((new (with-our-scopes (expand form))))
          (set! their-identifiers (car outside))
          (set! current-host-form (cadr outside))
          new)))))
(define (with-our-scopes x)
  (cond ((symbol? x) (base x)) ((pair? x) (cons (with-our-scopes (car x)) (with-our-scopes (cdr x)))) (else x)))

(define (nothing-left form) 0)
(define (second x) (if (pair? (cdr x)) (list (cadr x)) '()))
(define (names-of-signature x)           ; ((name (parameter type) ...) ...)
  (let ((signature (if (pair? (cdr x)) (plain (cadr x)) '())))
    (if (and (list? signature) (pair? signature))
        (cons (car signature) (map (lambda (p) (let ((p (plain p))) (if (pair? p) (car p) #f))) (cdr signature)))
        '())))
(define-host-form 'define-host expand-define-host names-of-signature nothing-left)
(define-host-form 'define-host-constant expand-define-constant second nothing-left)
(define-host-form 'define-host-type expand-define-type second nothing-left)
(define-host-form 'define-host-struct expand-define-struct second nothing-left)
(define-host-form 'define-for-host expand-define-for-host names-of-signature
  (lambda (form)                         ; the procedure's body
    (let ((n (length form))) (max 0 (- n (if (and (> n 2) (type-is? (caddr form) 'if-escape)) 4 3))))))
(define-host-form 'host-declare expand-declare (lambda (x) '()) nothing-left)
(define-host-form 'host-link expand-link (lambda (x) '()) nothing-left)

;; ---- Strings ------------------------------------------------------------------------------------------------------

(define (string-type? type) (eq? (type-base type) 'string))

(set! to-host
  (lambda (f name type e)
    (cond ((string-type? type)
           (let ((bytes `(if (text? ,e) (text->utf8 ,e) (%trap 'host-argument ,e '#(,f ,name ,type)))))
             (if (type-has? type 'maybe) `(if ,e ,bytes #f) bytes)))
          ((and (type-is? (type-base type) 'function) (any string-type? (cadr (type-base type))))
           `(if (procedure? ,e) ,(from-host (type-base type) e) ,e))   ; what is none will be refused
          (else e))))
(set! from-host
  (lambda (type e)
    (cond ((string-type? type)
           (if (type-has? type 'maybe) `(let ((bytes ,e)) (if bytes (%bytes->text bytes) #f)) `(%bytes->text ,e)))
          ((and (type-is? type 'function) (any string-type? (cadr type)))
           (let ((names (map (lambda (i) (symbol-append 'a (string->symbol (number->string i)))) (iota (length (cadr type))))))
             `(lambda ,names (,e ,@(map from-host (cadr type) names)))))
          (else e))))

;; ---- The library ----------------------------------------------------------------------------------------------------

;; Known to the compiler and the REPL, not to the `eval' of a program: see `provide-eval'.
(define (provide-host-library!)
  (for-each (lambda (name) (bind! name base-scopes 0 (cons 'global name) '())) host-procedures)
  (table-set! library-exports '(tower host)
              (map (lambda (name) (cons name (lookup name base-scopes))) (append host-forms host-procedures))))
(provide-host-library!)
