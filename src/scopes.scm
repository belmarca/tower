;; Whose name is it? Identifiers with sets of scopes, after Matthew Flatt, "Binding as Sets
;; of Scopes" (POPL 2016). See docs/EXPANDER.md. This file knows nothing of any language.
;;
;; Each binding form makes a scope, and adds it to all that it encloses. A binding belongs
;; to a symbol with a set of scopes. A reference means the binding of its symbol whose set is
;; the largest among the subsets of its own.

(define-record scope
  number                                 ; the newer, the larger
  use-in                                 ; #f; or a context, for the scope of one use of a macro there
  expansion?                             ; does it mark what one expansion of a macro has inserted?
  bindings                               ; those whose newest scope this is: a list, or symbol -> list
  sets)                                  ; ((set . this scope added to it) ...)

(define scope-count 0)
(define (make-new-scope use-in expansion? bindings)
  (set! scope-count (+ scope-count 1))
  (make-scope scope-count use-in expansion? bindings '()))
(define (new-scope) (make-new-scope #f #f '()))
(define (new-expansion-scope) (make-new-scope #f #t '()))
(define (new-use-scope context) (make-new-scope context #f '()))
(define (new-module-scope) (make-new-scope #f #f (make-table)))      ; will have many bindings

;; ---- Sets ----------------------------------------------------------------------------------

;; A set is a list of scopes, the newest first. There is only one of each: equal ones are eq?.
(define-record scopes newest others)     ; not empty; the empty set is ()

;; Add a scope that is newer than all in the set.
(define (add-scope scope set)
  (let ((known (assq set (scope-sets scope))))
    (if known (cdr known)
        (let ((new (make-scopes scope set)))
          (if (not (or (null? set) (newer? scope (scopes-newest set)))) (error "add-scope: not a new scope"))
          (set-scope-sets! scope (cons (cons set new) (scope-sets scope)))
          new))))
(define (newer? a b) (> (scope-number a) (scope-number b)))

;; The set of an object with the set `inner' that stands in a place with `outer'. All in outer are
;; newer (docs/EXPANDER.md says why); if ever they are not, add-scope complains.
(define (join outer inner)
  (cond ((null? outer) inner)
        ((null? inner) outer)
        (else (add-scope (scopes-newest outer) (join (scopes-others outer) inner)))))

;; Remove the scope if it is there, add it if not.
(define (flip-scope scope set)
  (cond ((null? set) (add-scope scope set))
        ((eq? (scopes-newest set) scope) (scopes-others set))
        ((newer? scope (scopes-newest set)) (add-scope scope set))
        (else (add-scope (scopes-newest set) (flip-scope scope (scopes-others set))))))

;; For a name that is defined in the context: without the scopes for uses of macros there. But a name that
;; comes from the template of another macro is a new one, whatever happened to it before.
(define (without-uses set context)
  (cond ((or (null? set) (scope-expansion? (scopes-newest set))) set)
        ((eq? (scope-use-in (scopes-newest set)) context) (without-uses (scopes-others set) context))
        (else (add-scope (scopes-newest set) (without-uses (scopes-others set) context)))))

;; For a template: without the scopes of the bindings around it that belong to its transformer, which are newer than the number. So the
;; same name is the same in all templates of a transformer, whatever variables it has there.
(define (without-bindings set number)
  (cond ((or (null? set) (<= (scope-number (scopes-newest set)) number)) set)
        ((or (scope-expansion? (scopes-newest set)) (table? (scope-bindings (scopes-newest set))))
         (add-scope (scopes-newest set) (without-bindings (scopes-others set) number)))
        (else (without-bindings (scopes-others set) number))))

(define (subset? a b)
  (cond ((or (eq? a b) (null? a)) #t)
        ((null? b) #f)
        ((eq? (scopes-newest a) (scopes-newest b)) (subset? (scopes-others a) (scopes-others b)))
        ((newer? (scopes-newest a) (scopes-newest b)) #f)
        (else (subset? a (scopes-others b)))))

(define (in-set? scope set)
  (if (null? set) #f (or (eq? (scopes-newest set) scope) (in-set? scope (scopes-others set)))))

;; ---- Syntax objects ------------------------------------------------------------------------------

;; A form always stands in a place, which has a set of scopes. Elsewhere it is a syntax object:
;; the scopes belong to everything in the datum, which may contain other such objects. An identifier
;; is a symbol, or an object with a symbol. The datum is never an object itself.
(define-record stx datum scopes)

;; Take x from a place with this set.
(define (wrap x set)
  (cond ((null? set) x)
        ((stx? x) (let ((all (join set (stx-scopes x)))) (if (eq? all (stx-scopes x)) x (make-stx (stx-datum x) all))))
        ((or (symbol? x) (pair? x) (vector? x)) (make-stx x set))
        (else x)))

(define (bare x) (if (stx? x) (stx-datum x) x))
(define (scopes-of x set) (if (stx? x) (join set (stx-scopes x)) set))        ; of x in a place
(define (identifier? x) (symbol? (bare x)))

;; x, which should be a list, without objects in its spine: the elements get their scopes.
;; They still stand in the same place.
(define (plain x)
  (define (elements x set)
    (cond ((stx? x) (elements (stx-datum x) (join set (stx-scopes x))))
          ((pair? x) (cons (wrap (car x) set) (elements (cdr x) set)))
          (else (wrap x set))))
  (let loop ((l x))
    (cond ((pair? l) (loop (cdr l))) ((and (stx? l) (not (symbol? (stx-datum l)))) (elements x '())) (else x))))

(define (flip x scope)                   ; everywhere in x, the result of a macro
  (cond ((stx? x) (make-stx (stx-datum x) (flip-scope scope (stx-scopes x))))
        ((pair? x) (let ((a (flip (car x) scope)) (d (flip (cdr x) scope))) (if (and (eq? a (car x)) (eq? d (cdr x))) x (cons a d))))
        ((vector? x) (vector-map (lambda (e) (flip e scope)) x))
        (else x)))

;; Do two identifiers, each in its place, have the same symbol and the same scopes?
(define (same-name? a set-a b set-b)
  (and (eq? (bare a) (bare b)) (eq? (scopes-of a set-a) (scopes-of b set-b))))

;; ---- Bindings ---------------------------------------------------------------------------------------

(define-record binding symbol scopes phase
  meaning                                ; whatever the language wants
  where)                                 ; for messages

(define (bindings-of symbol scope)
  (let ((l (scope-bindings scope))) (if (table? l) (table-ref l symbol '()) l)))

;; The binding of exactly this symbol, set and phase, or #f
(define (own-binding symbol set phase)
  (find (lambda (b) (and (eq? (binding-symbol b) symbol) (eq? (binding-scopes b) set) (eq? (binding-phase b) phase)))
        (bindings-of symbol (scopes-newest set))))

(define highest-phase 0)                 ; of all bindings
(define (bind! symbol set phase meaning where)
  (if (> phase highest-phase) (set! highest-phase phase))
  (let ((old (own-binding symbol set phase)) (scope (scopes-newest set)))
    (if old
        (begin (set-binding-meaning! old meaning) (set-binding-where! old where))
        (let ((l (cons (make-binding symbol set phase meaning where) (bindings-of symbol scope))))
          (if (table? (scope-bindings scope)) (table-set! (scope-bindings scope) symbol l) (set-scope-bindings! scope l))))))

;; The binding that a reference means, or #f. A binding whose set is all of the reference's from its newest
;; scope on is the largest: other candidates are kept in older scopes, so they are subsets of
;; it. That is the usual case; for others we have to see all candidates.
(define (find-binding symbol set phase)
  (let next-scope ((rest set))
    (if (null? rest) #f
        (let look ((l (bindings-of symbol (scopes-newest rest))) (other? #f))
          (cond ((pair? l)
                 (cond ((not (binds? (car l) symbol phase)) (look (cdr l) other?))
                       ((eq? (binding-scopes (car l)) rest) (car l))
                       (else (look (cdr l) (or other? (subset? (binding-scopes (car l)) set))))))
                (other? (largest-binding (candidates symbol rest phase) symbol))
                (else (next-scope (scopes-others rest))))))))

;; Not a closure in find-binding, which is called for each name of a program.
(define (binds? b symbol phase) (and (eq? (binding-symbol b) symbol) (eq? (binding-phase b) phase)))
(define (candidates symbol set phase)
  (let loop ((rest set))
    (if (null? rest) '()
        (append (filter (lambda (b) (and (binds? b symbol phase) (subset? (binding-scopes b) set))) (bindings-of symbol (scopes-newest rest)))
                (loop (scopes-others rest))))))

(define (largest-binding l symbol)
  (define (size set) (if (null? set) 0 (+ 1 (size (scopes-others set)))))
  (let ((best (fold-left (lambda (a b) (if (> (size (binding-scopes b)) (size (binding-scopes a))) b a)) (car l) (cdr l))))
    (for-each (lambda (b) (if (not (subset? (binding-scopes b) (binding-scopes best))) (ambiguous symbol best b))) l)
    best))
(define (ambiguous symbol a b) (error "ambiguous:" symbol))        ; the language replaces it by a better message
