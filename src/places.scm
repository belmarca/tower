;; Types over a whole program: for improve.scm. docs/TYPES.md says why it is right.
;;
;; What improve.scm learns on a path through a procedure ends with that path. Here we find the types of places, where a
;; value waits until it is read elsewhere:
;;
;;   a parameter, and the result, of a procedure of the program
;;   a variable that a closure has captured
;;   a global variable of the program
;;   a field of the records of a type that the program defines
;;
;; The type of a place is the join of the types of all that is ever stored there. We suppose first that nothing is, and nothing
;; runs but the start of the program; go through that code with improve.scm, which notes what it sees being stored
;; and called; and go through a procedure again when a place that it reads has changed. At the end, what was supposed is what was found.
;;
;; This needs all the code that can store something. So what others can use whose code we do not see, `roots', can have any type;
;; `names-of-others' in compile.scm finds out what that is. It is all that a module defines, and in most programs
;; nothing. The parameters of a procedure that is used as a value can be anything, too.
;;
;; The idea is old: sets of types that flow through the whole program are in J. M. Siskind's compiler Stalin (1999) and, as 0-CFA,
;; in O. Shivers, Control-Flow Analysis in Scheme (PLDI 1988). Ours is their simplest form: one type for each place, for all calls.

(define places? #f)                      ; do we know the places of this program?
(define searching? #f)                   ; are we still looking for them?

;; fact: as in facts.scm, but without variables; or none, so far. readers: the procedures that have read it.
(define-record slot fact readers)
(define (new-slot fact) (make-slot fact '()))

;; What the search knows of a procedure. params, free: lists of places
(define-record notes proc params result free reached? waiting? escapes?)
(define procedure-notes (make-table))   ; label -> notes, of the program
(define global-slots (make-table))      ; name -> place, of globals of the program
(define record-types (make-table))       ; number of the variable for the descriptor -> record-type, of the program
(define-record layout fields)         ; list of places

(define work '())                        ; those to go through, again
(define this-label #f)                   ; that which we are going through
(define (this-known) (table-ref procedure-notes this-label #f))

;; ---- Reading and storing ---------------------------------------------------------------------

(define (fact-for-others fact)           ; what is true outside of the procedure
  (cond ((pair? fact) (make-range (cadr fact) (caddr fact) '() '()))
        ((eq? fact 'bound) 'any)
        (else fact)))

(define (read-slot p)
  (if (and searching? (not (memq this-label (slot-readers p)))) (set-slot-readers! p (cons this-label (slot-readers p))))
  (slot-fact p))

(define (store! p fact)
  (if searching?
      (let* ((old (slot-fact p)) (new (fact-for-others fact))
             (new (if (eq? old 'none) new (widened old (type-join old new)))))
        (when (not (same-fact? old new))
          (set-slot-fact! p new)
          (for-each wake! (slot-readers p))))))

(define (wake! label)
  (let ((p (table-ref procedure-notes label #f)))
    (when (not (notes-waiting? p))
      (set-notes-waiting?! p #t)
      (set! work (cons label work)))))

;; Global variables that change are here, too. Any other type: improve.scm follows the variable itself on its path.
(define (global-fact name) (let ((p (table-ref global-slots name #f))) (if p (read-slot p) 'any)))

(define (free-fact i) (let ((k (this-known))) (if k (read-slot (list-ref (notes-free k) i)) 'any)))

(define (field-slot type i)             ; #f: we do not know what is there
  (let ((t (and (var? type) (table-ref record-types (var-id type) #f))))
    (and t (pair? i) (fixnum? (cadr i)) (<= 1 (cadr i) (length (layout-fields t)))
         (list-ref (layout-fields t) (- (cadr i) 1)))))
;; That a field holds flonums would have to be proved by src/ir-check.scm, too, so we do not say it.
(define (field-fact type i) (let* ((p (field-slot type i)) (fact (if p (read-slot p) 'any))) (if (eq? fact 'flo) 'any fact)))

;; An operation that may store something, with its operands.
(define (note-stores! s)
  (case (car s)
    ((set-global!) (let ((p (table-ref global-slots (cadr s) #f))) (if p (store! p (fact-of (caddr s))))))
    ((closure)
     (let ((k (table-ref procedure-notes (cadr s) #f)))
       (if k (for-each (lambda (p a) (store! p (fact-of a))) (notes-free k) (cddr s)))))
    ((closure-set!)
     (let* ((made (var-value (cadr s))) (k (and (pair? made) (eq? (car made) 'closure) (table-ref procedure-notes (cadr made) #f))))
       (cond (k (store! (list-ref (notes-free k) (caddr s)) (fact-of (cadddr s))))
             (else (error "closure-set! of an unknown closure" s)))))
    ((%record)
     (let ((type (descriptor (cadr s))))
       (cond (type (let ((t (table-ref record-types (var-id type) #f)))
                     (if t (for-each (lambda (p a) (store! p (fact-of a))) (layout-fields t) (cddr s)))))
             ((not (constant? (cadr s))) (forget-fields!)))))
    ((%record-set!) (store-field! (type-of (cadr s)) (caddr s) (cadddr s)))
    ((%record-cas!) (store-field! (type-of (cadr s)) (caddr s) (list-ref s 4)))))

(define (store-field! type i a)
  (cond ((field-slot type i) => (lambda (p) (store! p (fact-of a))))
        ((not (and (var? type) (pair? i))) (forget-fields!))))      ; else it is a type of the library

;; Something may store anything in any record.
(define fields-forgotten? #f)
(define (forget-fields!)
  (when (and searching? (not fields-forgotten?))
    (set! fields-forgotten? #t)
    (table-for-each (lambda (id t) (forget-type! t)) record-types)))
(define (forget-type! t) (for-each (lambda (p) (store! p 'any)) (layout-fields t)))

;; ---- Calls -----------------------------------------------------------------------------------------

;; These never return: the first by what they are for, the others by R7RS, except for what the debugger does.
(define never-return '(%trap r7:raise r7:error exit r7:exit r7:emergency-exit %exit))

;; The type of what a call of f with these arguments returns; none: it never does.
(define (call-fact f args)
  (let* ((label (and (pair? f) (eq? (car f) 'known) (cadr f))) (k (and label (table-ref procedure-notes label #f))))
    (if (and k searching?)
        (begin (reach! label) (for-each (lambda (p a) (store! p (fact-of a))) (notes-params k) args)))
    (cond ((and places? (memq label never-return)) 'none)
          (k (read-slot (notes-result k)))
          (else 'any))))

(define (note-result! fact)              ; of the procedure that we are going through
  (if (and searching? (not (eq? fact 'none))) (store! (notes-result (this-known)) fact)))

(define (reach! label)
  (let ((k (table-ref procedure-notes label #f)))
    (when (and k (not (notes-reached? k)))
      (set-notes-reached?! k #t)
      (look-at-values! (notes-proc k))
      (wake! label))))
(define (escape! label)                  ; it is a value, so anybody may call it
  (let ((k (table-ref procedure-notes label #f)))
    (when (and k (not (notes-escapes? k)))
      (set-notes-escapes?! k #t)
      (for-each (lambda (p) (store! p 'any)) (notes-params k))
      (reach! label))))

;; ---- What is used as a value --------------------------------------------------------------------------

;; Procedures, once somebody can get them; and descriptors: who has one can make and change records of this type.
(define (look-at-values! proc)
  (define descriptors '())               ; ((variable . record-type) ...)
  (define (value! a)
    (cond ((record? a) (let ((d (assq a descriptors))) (if d (forget-type! (cdr d)))))
          ((eq? (car a) 'proc) (escape! (cadr a)) (name! (cadr a)))))
  (define (name! n) (if (memq n '(%record %make-record %record-set! %record-cas!)) (forget-fields!)))
  (define (values! l) (for-each value! l))
  (define (operation! s)
    (if (atom? s) (value! s)
        (case (car s)
          ((free self) #f)
          ((global %global) (name! (cadr s)))
          ((known) (name! (cadr s)) (values! (cddr s)))
          ((closure) (escape! (cadr s)) (values! (cddr s)))
          ((set-global!) (value! (caddr s)))
          ((closure-set!) (value! (cadddr s)))
          ((%record) (values! (cddr s)))
          ((%record?) (value! (cadr s)))
          (else (values! (cdr s))))))
  (define (arguments! f args) (operation! f) (values! (if (and (equal? f '(known %trap)) (pair? args)) (cdr args) args)))
  (let walk ((t (list-ref proc 5)))
    (case (car t)
      ((let)
       (let* ((s (caddr t)) (type (and (pair? s) (memq (car s) '(global %global)) (descriptor-named (cadr s))))
              (known (and type (table-ref record-types (var-id type) #f))))
         (if known (set! descriptors (cons (cons (cadr t) known) descriptors)))
         (operation! s)
         (walk (cadddr t))))
      ((do) (operation! (cadr t)) (walk (caddr t)))
      ((call) (arguments! (caddr t) (cadddr t)) (walk (list-ref t 4)))
      ((tail) (arguments! (cadr t) (caddr t)))
      ((if) (operation! (cadr t)) (walk (caddr t)) (walk (cadddr t)))
      ((join) (walk (cadddr t)) (walk (list-ref t 4)))
      ((loop) (values! (cadddr t)) (walk (list-ref t 4)))
      ((goto) (values! (cddr t)))
      (else (values! (cdr t))))))        ; return, tail-apply, return-to

;; ---- The search ------------------------------------------------------------------------------------------

;; items: the definitions of the program that `procs' were made from. roots: labels and globals that others know by name.
;; Returns those of the procedures that can run.
(define (find-places! procs items roots)
  (define known-to-others (make-table))
  (forget-places!)
  (for-each (lambda (p)
              (match p
                ((_ label params rest? nfree . _)
                 (table-set! procedure-notes label
                   (make-notes p (map (lambda (x) (new-slot 'none)) params) (new-slot 'none)
                                         (map (lambda (i) (new-slot 'none)) (iota nfree)) #f #f #f)))))
            procs)
  (for-each (lambda (name) (table-set! known-to-others name #t)) roots)
  (for-each (lambda (i)
              (match i
                (('define name value)
                 (if (not (or (table-has? procedure-notes name) (table-ref known-to-others name #f) (table-ref bound-globals name #f)))
                     (table-set! global-slots name (new-slot 'none)))
                 (match value
                   (('prim '%record ''#f _ ('quote fields))
                    (if (and (global-fixed? (global-info name)) (table-has? global-slots name))
                        (table-set! record-types (var-id (global-variable name)) (make-layout (map (lambda (f) (new-slot 'none)) fields)))))
                   (_ #f)))
                (_ #f)))
            items)
  (set! places? #t)
  (set! searching? #t)
  (reach! '%main)
  (for-each escape! roots)
  (for-each (lambda (p) (if (table-ref bound-globals (cadr p) #f) (escape! (cadr p)))) procs)        ; the library calls these, or C does
  (go-through-work!)
  ;; Procedures of the program that never return are most often those that raise an error. What follows their calls is kept: the variables
  ;; that it needs are in the backtrace.
  (let again ()
    (define (never-returns? p)
      (let ((k (table-ref procedure-notes (cadr p) #f)))
        (and (notes-reached? k) (eq? (slot-fact (notes-result k)) 'none) (not (memq (cadr p) never-return)) k)))
    (let ((l (filter never-returns? procs)))
      (for-each (lambda (p) (store! (notes-result (never-returns? p)) 'any)) l)
      (go-through-work!)
      (if (pair? l) (again))))
  (set! searching? #f)
  (filter (lambda (p) (notes-reached? (table-ref procedure-notes (cadr p) #f))) procs))
(define (go-through-work!)
  (when (pair? work)
    (let ((l (reverse work)))
      (set! work '())
      (for-each (lambda (label)
                  (let ((k (table-ref procedure-notes label #f)))
                    (set-notes-waiting?! k #f)
                    (find-types (notes-proc k))))
                l)
      (go-through-work!))))
(define (forget-places!)
  (set! places? #f) (set! searching? #f) (set! fields-forgotten? #f)
  (set! procedure-notes (make-table)) (set! global-slots (make-table)) (set! record-types (make-table))
  (set! work '()))
