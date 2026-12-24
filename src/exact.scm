;; Files with exact numbers of any size: docs/NUMBERS.md.
;;
;; Such a file, a program or a module, starts with the form (exact-numbers). What it calls + is
;; then `exact:+' from one more part of the library, lib/exact.scm; so for each name x of
;; which that file defines a variation exact:x, unless the program has an x of its own. The
;; library's own procedures go on using the core's arithmetic, and so do modules without the form.
;;
;; There are also procedures that the library calls to find out about objects that it does
;; not know, for printing, comparing or reading them: the hooks. If a file of the
;; program has exact numbers, those of lib/exact.scm take their place. A program with the form
;; (exact-library) gets only that: this compiler has it, since the programs that it
;; runs might want exact numbers.

;; %exact-syntax? (lib/exact.scm) is true while we read and expand such a file: see
;; `this-state' in src/modules.scm. In a REPL, it stays true.
(define unit-begun? #f)                  ; has this file had a form that `opening-form?' does not accept?
(define (opening-form? x)
  (and (pair? x)
       (or (memq (car x) '(exact-numbers module-name))
           (and (eq? (car x) 'include) (pair? (cdr x)) (string? (cadr x)) (library-file? (cadr x))))))

(define (want-exact-numbers! form)
  (check-syntax (equal? form '(exact-numbers)) form)
  (if (and unit-begun? (not interactive?)) (syntax-error "(exact-numbers) must be the first form of the file" form))
  (set! %exact-syntax? #t)
  ;; When it runs, `read' will know these numbers. That is up to the program, not to its modules.
  (if this-unit '() (list '(call (global exact-numbers)))))
(table-set! top-forms 'exact-numbers want-exact-numbers!)

(define (with-exact-syntax exact? thunk)
  (let ((before %exact-syntax?))
    (set! %exact-syntax? exact?)
    (let ((value (thunk))) (set! %exact-syntax? before) value)))

;; Does the file being compiled need the exact numbers in the library, itself or for a module?
(define (exact-program?) (or %exact-syntax? (any unit-exact? (used-units))))
;; What follows this form may use the procedures of lib/exact.scm: they are known to `check-uses'.
(table-set! top-forms 'exact-library
  (lambda (form) (if (not exact-part) (expand-exact-part!)) (list '(call (global exact-library)))))
(define (exact-library-wanted? items) (member '(call (global exact-library)) items))

;; ---- The library ---------------------------------------------------------------------------

(define hooks '(%same-number? %hash-other %other->string %kind-of-other %read-number %use-exact-numbers!))

(define exact-names #f)                  ; a table of what lib/exact.scm defines; made with the items
(define exact-part #f)                   ; its items, if expanded but not used yet

;; It knows nothing of the program, whose macros may have been defined already.
(define (expand-exact-part!)
  (let ((saved (this-state)) (lines source-lines) (names (or library-names (cons macro-table user-globals))))
    (set-state! (list #f "" #f '() '() (make-table) (table-copy (car names)) '() (make-table) #f (table-copy (cdr names)) '() #f #f '() '() '()))
    (let ((items (expand-file (string-append library-directory "exact.scm") #t)))
      (set-state! saved)
      (set! source-lines lines)
      (set! exact-part (replace-globals items (table-from (map (lambda (h) (cons (exact-variation h) h)) hooks))))
      (set! exact-names (table-from (map (lambda (n) (cons n #t)) (defined-names exact-part))))
      (note-values! library-values exact-part))))        ; for check-uses
(define (table-from l)
  (let ((t (make-table))) (for-each (lambda (e) (table-set! t (car e) (cdr e))) l) t))

(define (exact-variation name) (string->symbol (string-append "exact:" (symbol->string name))))

(define (add-exact-part core)
  (if (not exact-part) (expand-exact-part!))
  (let ((exact exact-part))
    (set! exact-part #f)                 ; the optimizer changes it
    (set! library-procedures (append library-procedures (defined-names (without-definitions hooks exact))))
    (append (without-definitions hooks core) exact)))
(define (without-definitions names items)
  (filter (lambda (i) (not (and (eq? (car i) 'define) (memq (cadr i) names)))) items))

;; The library for code that will be linked to it. Which library that is, we do not
;; know: a module without exact numbers can be used in a program that has them. So the
;; hooks must be called: a body that mentions itself is never inlined.
(define (linkable library)
  (map (lambda (i)
         (match i
           (('define name ('lambda who params rest? _ source))
            (if (memq name hooks) (list 'define name (list 'lambda who params rest? (list 'global name) source)) i))
           (_ i)))
       library))

;; ---- The file -----------------------------------------------------------------------------

;; Names that the program defines, or that have been typed in the REPL. Those of modules never are the
;; library's: they have been replaced by full names.
(define own-globals (make-table))
(define (own? name) (and (not this-unit) (table-ref own-globals name #f)))

;; The items of the file just expanded, with its names resolved.
(define (exact-items items)
  (if (not %exact-syntax?) items
      (begin
        (if (not exact-names) (expand-exact-part!))
        (map (lambda (i) (exact-form i (lambda (n variation) (and (table-ref exact-names variation #f) (not (own? n)))) #t))
             items))))
(define (exact-name name)                ; what this global variable of the library is, in this file
  (let ((variation (exact-variation name)))
    (if (and %exact-syntax? exact-names (table-ref exact-names variation #f)) variation name)))

;; replaced?: does the library's variation take the place of this name? inline?: do the common
;; cases without a call.
(define (exact-form x replaced? inline?)
  (define (walk x)
    (cond ((not (pair? x)) x)
          ((eq? (car x) 'global) (list 'global (new-name (cadr x))))
          ((eq? (car x) 'set-global!) (list 'set-global! (new-name (cadr x)) (walk (caddr x))))
          ((eq? (car x) 'define) (list 'define (cadr x) (walk (caddr x))))
          ((eq? (car x) 'prim) (operation (cadr x) (map walk (cddr x)) inline? new-name))
          (else (map-core walk x))))
  (define (new-name n) (let ((variation (exact-variation n))) (if (replaced? n variation) variation n)))
  (walk x))

;; For the REPL, once the form (exact-numbers) has been evaluated: the library is here.
(define (exact-form-here x inline?)
  (if %exact-syntax? (exact-form x (lambda (n variation) (and (symbol-bound? variation) (not (own? n)))) inline?) x))

;; op: (procedure for all cases, test whether two fixnums are an easy case, and what to do
;; then, or #f; the operation on two flonums, or #f)
(define exact-operations
  '((+ %exact+ %sum-fits? %wrap+ +) (- %exact- %difference-fits? %wrap- -) (* %exact* %product-fits? %wrap* *)
    (/ %exact/ #f #f /)
    (= %exact= #f = =) (< %exact< #f < <) (> %exact> #f > >) (<= %exact<= #f <= <=) (>= %exact>= #f >= >=)
    (quotient exact:quotient %divides? quotient #f) (remainder exact:remainder %divides? remainder #f)
    (bitwise-and %exact-and #f bitwise-and #f) (bitwise-or %exact-or #f bitwise-or #f)
    (bitwise-xor %exact-xor #f bitwise-xor #f)))

;; Only called when something is no fixnum.
(define (rare-operation? name) (any (lambda (entry) (eq? (cadr entry) name)) exact-operations))

(define (operation op args inline? new-name)
  (define (prim . l) (cons 'prim l))
  (define (both test a b) (list 'if (prim test a) (prim test b) ''#f))
  (define (is? test x) (and (constant? x) (test (cadr x))))
  (cond ((eq? op '%negate)               ; (- x) is not (- 0 x) if x is 0.
         (if inline?
             (let ((x (new-var 'x)))
               (list 'let (list (list x (cadr args)))
                     (list 'if (prim 'flonum? x) (prim '%negate ''-1 x) (operation '- (list ''0 x) #t new-name))))
             (list 'call '(global %exact-negate) (cadr args))))
        ((assq op exact-operations) =>
         (lambda (entry)
           (let ((slow (cadr entry)) (easy? (caddr entry)) (on-fixnums (list-ref entry 3)) (on-flonums (list-ref entry 4)))
             (define (cases a b)
               (let* ((call (list 'call (list 'global slow) a b))
                      (flonum-constant? (or (is? flonum? a) (is? flonum? b)))
                      (general (cond ((not on-flonums) call)
                                     (flonum-constant? ; so the result is a flonum, too, if it is a number
                                      (list 'if (both 'flonum? a b) (prim on-flonums a b)
                                            (if (memq op '(+ - * /)) (prim '* call ''1.) call)))
                                     ((or (is? fixnum? a) (is? fixnum? b)) call)
                                     (else (list 'if (both 'flonum? a b) (prim on-flonums a b) call)))))
                 (cond ((or flonum-constant? (not on-fixnums)) general)
                       ((eq? easy? '%divides?)
                        ;; Only a division by 0 or -1 is difficult. Most often b is a constant.
                        (if (is? fixnum? b)
                            (if (> (cadr b) 0) (list 'if (prim 'fixnum? a) (prim on-fixnums a b) general) general)
                            (list 'if (list 'if (both 'fixnum? a b) (prim '> b ''0) ''#f) (prim on-fixnums a b) general)))
                       (easy? (list 'if (prim easy? a b) (prim on-fixnums a b) general))
                       (else (list 'if (both 'fixnum? a b) (prim on-fixnums a b) general)))))
             (if inline?
                 (with-atoms args cases)
                 (cons 'call (cons (list 'global slow) args))))))
        ((not (eq? (new-name op) op)) (cons 'call (cons (list 'global (new-name op)) args)))
        (else (cons 'prim (cons op args)))))

;; Bind the two arguments to variables, in order, except constants.
(define (with-atoms args f)
  (let* ((atoms (map (lambda (e) (if (constant? e) e (new-var 'x))) args))
         (bindings (filter (lambda (b) (record? (car b))) (map list atoms args)))
         (body (apply f atoms)))
    (if (null? bindings) body (list 'let bindings body))))
