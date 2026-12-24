;; Programs with exact numbers of any size: docs/NUMBERS.md.
;;
;; Such a program starts with the form (exact-numbers). It is compiled with one more part
;; of the library, lib/exact.scm, and what it calls + is `exact:+' from there; so for each
;; name x of which that file defines a variation exact:x, unless the program defines x
;; itself. The library's own procedures go on using the core's arithmetic.
;;
;; There are also names %x that the library calls to find out about objects that it does not
;; know, for printing, comparing or reading them. They are replaced by exact:%x in the
;; library. The form (exact-library) does only that: this compiler has it, since the
;; programs that it runs might want exact numbers.

;; ---- Which numbers? ------------------------------------------------------------------------

;; For the program in this file: exact, library, or #f, for those of the core.
(define (numbers-wanted path)
  (let ((port (open-input-file path)))
    (let loop ()
      (let* ((form (read port))
             (wanted (cond ((equal? form '(exact-numbers)) 'exact) ((equal? form '(exact-library)) 'library) (else #f))))
        (if (and (pair? form) (eq? (car form) 'include) (pair? (cdr form)) (string? (cadr form)) (library-file? (cadr form)))
            (loop)
            (begin (close-input-port port) wanted))))))

(define (check-numbers program wanted)
  (if (and (not (eq? wanted 'exact)) (member '(call (global exact-numbers)) program))
      (error (string-append source-file ": (exact-numbers) must be the first form of the program"))))

(define (exact-variation name) (string->symbol (string-append "exact:" (symbol->string name))))
(define (variation-of name)              ; exact:x -> x
  (let ((s (symbol->string name))) (string->symbol (substring s 6 (string-length s)))))

;; The library with the exact numbers added.
(define (add-exact-numbers library)
  (let* ((exact (expand-file (string-append library-directory "exact.scm") #t))
         (replaced (map variation-of (filter (lambda (n) (string-prefix? "exact:%" (symbol->string n))) (defined-names exact)))))
    (append (rename-globals (filter (lambda (i) (not (and (eq? (car i) 'define) (memq (cadr i) replaced)))) library)
                            replaced "exact:")
            exact)))

;; ---- The program -----------------------------------------------------------------------------

(define own-globals (make-table))        ; names that the program defines

;; items: of a program that has exact numbers. available?: is this name defined by the library?
;; inline?: do the common cases without a call.
(define (use-exact-numbers items available? inline?)
  (for-each (lambda (n) (table-set! own-globals n #t)) (defined-names items))
  (map (lambda (i) (exact-form i available? inline?)) items))

(define (exact-form x available? inline?)
  (define (walk x)
    (cond ((not (pair? x)) x)
          ((eq? (car x) 'global) (list 'global (new-name (cadr x))))
          ((eq? (car x) 'set-global!) (list 'set-global! (new-name (cadr x)) (walk (caddr x))))
          ((eq? (car x) 'define) (list 'define (cadr x) (walk (caddr x))))
          ((eq? (car x) 'prim) (operation (cadr x) (map walk (cddr x)) inline? new-name))
          (else (map-core walk x))))
  (define (new-name n)
    (let ((variation (exact-variation n)))
      (if (and (not (table-ref own-globals n #f)) (available? variation)) variation n)))
  (walk x))

;; For the REPL, once the form (exact-numbers) has been evaluated: the library is here.
(define (exact-form-here x inline?)
  (if %exact-syntax? (exact-form x symbol-bound? inline?) x))

;; op: (procedure for all cases, test whether two fixnums are an easy case, and what to do
;; then, or #f; the operation on two flonums, or #f)
(define exact-operations
  '((+ %exact+ %sum-fits? %wrap+ +) (- %exact- %difference-fits? %wrap- -) (* %exact* %product-fits? %wrap* *)
    (/ %exact/ #f #f /)
    (= %exact= #f = =) (< %exact< #f < <) (> %exact> #f > >) (<= %exact<= #f <= <=) (>= %exact>= #f >= >=)
    (quotient exact:quotient %divides? quotient #f) (remainder exact:remainder %divides? remainder #f)
    (bitwise-and %exact-and #f bitwise-and #f) (bitwise-or %exact-or #f bitwise-or #f)
    (bitwise-xor %exact-xor #f bitwise-xor #f)))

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
