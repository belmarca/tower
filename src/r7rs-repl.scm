;; The REPL and the debugger for R7RS programs: src/repl.scm with other procedures
;; for what depends on the language. What is typed is expanded by src/r7rs.scm, in the
;; environment of the program: with its imports, macros and definitions.

;; The front end serves two masters. For the program's `eval' it knows only the standard
;; libraries (see `provide-eval'); for us, also those that the program has loaded. This is our
;; side: ((exports loading library-root instance warn-unbound project-directories) . module), where module is the program's top level.
(define our-world #f)

;; Of what is typed, other names may be defined later.
(define (warn-of-forgotten-import symbol where)
  (let ((message (forgotten-import symbol))) (if message (warn #f message symbol))))

(define (in-our-world thunk)
  (define (world) (list library-exports loading library-root instance warn-unbound project-directories))
  (define (enter! w)
    (set! library-exports (car w)) (set! loading (cadr w)) (set! library-root (caddr w)) (set! instance (cadddr w)) (set! project-directories (list-ref w 5))
    (set! warn-unbound (car (cddddr w))))
  (%expanding
   (lambda ()
     (let ((theirs (world)))
       (define (leave!) (set-car! our-world (world)) (enter! theirs))
       (enter! (car our-world))
       (let ((result (try (lambda () (at-phase 0 thunk)) (lambda (c) (leave!) (r7:raise c)))))
         (leave!)
         result)))))

;; ---- Read, evaluate, print --------------------------------------------------------------------

(define (typed-into port) (make-reader port (lambda (pair line) (identity-set! source-places pair (cons "typed" line))) #f '()))
(define typed-forms                      ; its port is also that of (current-input-port)
  (typed-into stdin))
(set! input-changed (lambda () (set! typed-forms (typed-into repl-input))))
(set! read-with-lines (lambda (port) (%read-next typed-forms)))

(set! evaluate
  (lambda (x variables)
    (if (or (null? variables) (top-level-form? x))
        (evaluate-items (expanding (lambda () (in-our-world (lambda () (expand-with-libraries (list x) (cdr our-world)))))))
        (let* ((distinct (remove-shadowed variables)) (module (cdr our-world)) (set (add-scope (new-scope) (module-scopes module)))
               (vars (bind-variables! (map car distinct) set x))
               (body (expanding (lambda () (in-our-world (lambda () (in-module module (lambda () (expand-r7rs x set)))))))))
          (eval-core (list 'let (map (lambda (var v) (list var (list 'quote (cdr v)))) vars distinct) body))))))

(define (top-level-form? x)
  (and (pair? x) (memq (car x) (append '(begin define begin-for-syntax define-for-syntax define-macro define-values define-record-type define-syntax import define-library include)
                                     host-forms)) #t))

(set! load-file
  (lambda (path)
    (let ((path (if (text? path) (text->utf8 path) path)) (saved source-file))
      (set! source-file path)
      (for-each (lambda (x) (evaluate x '())) (read-source-file path #f))
      (set! source-file saved))))

(set! show
  (lambda (v)
    (for-each (lambda (v)
                (when (not (void? v))
                  ;; Labels for cycles; but not all of what is large
                  (%write-datum (if (or (> (%steps-left v 1000) 0) (%find-cycles v)) v (%shortened v 20 200)) stdout #t)
                  (newline)))
              (%values->list v))))

(set! expand-once
  (lambda (x)
    (let* ((set (module-scopes (cdr our-world))) (meaning (and (pair? x) (identifier? (car x)) (lookup (car x) set))))
      (if (macro? meaning) (strip (in-our-world (lambda () (apply-macro meaning x set)))) x))))

(set! show-steps
  (lambda (x)
    (define module (cdr our-world))
    (define n 0)
    (define (show name place before after)
      (set! n (+ n 1))
      (print n ". " name (if place (string-append ", defined at " place) ""))
      (show-source before) (write-string "=>\n") (show-source after))
    (expanding
      (lambda ()
        (in-our-world
          (lambda ()
            (watch-steps show
              (lambda ()
                (if (top-level-form? x) (expand-program (list x) module)
                    (in-module module (lambda () (expand-r7rs x (module-scopes module)))))))))))))

(set! show-source (lambda (x) (pretty-print (core-source x) stdout)))

;; Typed as f, it is main:f in the core, or something imported.
(set! meaning
  (lambda (name)
    (let ((m (lookup name (module-scopes (cdr our-world)))))
      (if (and (pair? m) (eq? (car m) 'global)) (cdr m) (module-global name (cdr our-world))))))
(set! compile-definitions (lambda (program) (compile-module (r7rs-library (expand-library #t)) program)))

;; ---- Errors --------------------------------------------------------------------------------------

(set! error-message %exception->string)

;; `raise' and `error' do not return in R7RS; but they do if ,return says so.
(set! returning (lambda (c) (set! %returned c)))

;; Leaving what has failed also leaves its calls to dynamic-wind.
(set! leaving
  (lambda (leave)
    (let ((outside (%winds)))
      (lambda (x) (%rewind! (%winds) outside) (leave x)))))

(set! program-frames
  (let ((core-frames program-frames))
    (lambda (l ours)
      (filter (lambda (f) (not (%frame-from? f '("lib/control.scm" "src/scopes.scm" "src/patterns.scm" "src/r7rs.scm")))) (core-frames l ours)))))

;; ---- Going on line by line --------------------------------------------------------------------------

;; As in src/debugger.scm: the definition is expanded again, with marks where a new line starts. Here it is an `item' of
;; the expander, which knows its scopes, and what its names mean is known by its module.
(set! note-item!
  (lambda (item module)
    (let ((place (place-of (list (item-source item)))))
      (if (and place (= current-phase 0))
          (let ((lines '()))
            (define (walk x)
              (cond ((stx? x) (walk (stx-datum x)))
                    ((pair? x)
                     (let ((p (identity-ref source-places x #f)))
                       (if (and p (string=? (car p) (car place))) (set! lines (cons (cons #f (cdr p)) lines))))
                     (walk (car x))
                     (walk (cdr x)))))
            (if (not (circular? (strip (item-source item)))) (walk (item-source item)))
            (table-set! sources-known (item-variable item) (make-written (item-variable item) item lines (car place) module)))))))
(define (item-source item) (let ((form (item-form item))) (if (procedure-form? form) (procedure-form-source form) form)))

(set! expand-by-lines
  (lambda (source)
    (define line #f)                     ; that of the expression around
    (define (mark x expand)
      (let* ((place (identity-ref source-places x #f)) (outer line)
             (new? (and place (string=? (car place) (written-file source)) (not (eqv? (cdr place) outer)))))
        (if new? (set! line (cdr place)))
        (let ((e (expand)) (here line))
          (set! line outer)
          (if (or (not new?) (not (pair? e)) (memq (car e) '(quote global lambda))) e
              (list 'begin (list 'call '(global %at-line) (list 'quote (position-in source here)) (list 'quote (core-source (strip x)))) e)))))
    (expanding
      (lambda ()
        (in-our-world
          (lambda ()
            (set! mark-form mark)
            (let ((e (try (lambda () (in-module (written-scope source) (lambda () (expand-item (written-x source)))))
                          (lambda (c) (set! mark-form #f) (r7:raise c)))))
              (set! mark-form #f)
              e)))))))

;; ,step stops at calls of all that the program and its libraries define, or that was typed.
(define program-names '())
(set! steppable-names
  (lambda ()
    (filter (lambda (n) (and (symbol-bound? n) (procedure? (symbol-value n))))
            (delete-duplicates (append program-names (map car definitions))))))

;; ---- Starting -------------------------------------------------------------------------------------

(define (debug-r7rs run)
  (let ((debug (debugger run)))
    (lambda (path arguments)
      (set! keep-source? #t)
      (watch-program!)
      (debug path arguments))))
(define (watch-program!)                 ; what is typed later means what it means in the program
  (set! note-program!
    (lambda (module items)
      (set! program-names (defined-names items))
      (set! our-world (cons (list library-exports loading library-root instance warn-of-forgotten-import project-directories) module)))))
(define (debug-recorded-r7rs run)
  (let ((debug (replayer run #t)))
    (lambda (log ignored) (watch-program!) (debug log ignored))))

(define (r7rs-repl files)
  (let ((module (new-module "main:")))
    (import! (cons '(tower declare) (map car r7rs-libraries)) module)
    (set! keep-source? #t)
    (set! our-world (cons (list library-exports '() "" "" warn-of-forgotten-import (find-project "")) module))
    (provide-eval)
    (set! %interaction-environment module)
    (repl files)))
