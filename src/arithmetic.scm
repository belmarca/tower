;; Arithmetic with exact numbers of any size and flonums, in files with (exact-numbers) (src/exact.scm), in R7RS programs
;; and in what they evaluate (src/r7rs.scm): the common cases in line, the others in lib/exact.scm.

;; op: (procedure for all cases, test whether two fixnums are an easy case, and what to do
;; then, or #f; the operation on two flonums, or #f)
(define exact-operations
  '((+ %exact+ %sum-fits? %wrap+ +) (- %exact- %difference-fits? %wrap- -) (* %exact* %product-fits? %wrap* *)
    (/ %exact/ #f #f /)
    (= %exact= #f = =) (< %exact< #f < <) (> %exact> #f > >) (<= %exact<= #f <= <=) (>= %exact>= #f >= >=)
    (quotient exact:quotient %divides? quotient #f) (remainder exact:remainder %divides? remainder #f)
    (truncate-quotient exact:truncate-quotient %divides? quotient #f) ; errors tell it from quotient
    (truncate-remainder exact:truncate-remainder %divides? remainder #f)
    (bitwise-and %exact-and #f bitwise-and #f) (bitwise-or %exact-or #f bitwise-or #f)
    (bitwise-xor %exact-xor #f bitwise-xor #f)))

;; Only called when something is no fixnum, or no complex number with flonums as parts.
(define rare-names '(r7:inexact r7:sqrt %exact-zero? %exact-positive? %exact-negative? %real-part-of %imag-part-of %rectangular-of %magnitude-of
                     %any-exact %any-inexact %any-exact? %any-inexact? %any-finite? %any-infinite? %any-nan?))
(define (rare-operation? name)
  (or (memq name rare-names)
      (any (lambda (entry) (eq? (cadr entry) name)) exact-operations)))

(define (operation op args inline? new-name)
  (define (prim . l) (cons 'prim l))
  (define (both test a b) (list 'if (prim test a) (prim test b) ''#f))
  (define (is? test x) (and (constant? x) (test (cadr x))))
  (cond ((eq? op '%negate)               ; (- x) is not (- 0 x) if x is 0.
         (if inline?
             (let ((x (new-var 'operand)))
               (list 'let (list (list x (cadr args)))
                     (list 'if (prim 'flonum? x) (prim '%negate ''-1 x) (operation '- (list ''0 x) #t new-name))))
             (list 'call '(global %exact-negate) (cadr args))))
        ((assq op exact-operations) =>
         (lambda (entry)
           (let ((slow (cadr entry)) (easy? (caddr entry)) (on-fixnums (list-ref entry 3)) (on-flonums (list-ref entry 4)))
             (define (cases a b)
               (let* ((call (list 'call (list 'global slow) a b))
                      (flonum-constant? (or (is? flonum? a) (is? flonum? b)))
                      (general (cond ((or (not on-flonums) (is? fixnum? a) (is? fixnum? b)) call)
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

;; The body that f makes of atoms: constants, or variables bound to the others, one after the other. So a
;; backtrace shows those that have been computed already.
(define (with-atoms args f)
  (let loop ((l args) (atoms '()))
    (cond ((null? l) (apply f (reverse atoms)))
          ((constant? (car l)) (loop (cdr l) (cons (car l) atoms)))
          (else (let ((x (new-var 'operand)))
                  (list 'let (list (list x (car l))) (loop (cdr l) (cons x atoms))))))))
