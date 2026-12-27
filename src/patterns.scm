;; Patterns and templates of macros: for syntax-rules, and for syntax-case and syntax.
;;
;; Patterns with ellipses are from Kohlbecker and Wand, "Macro-by-Example", POPL 1987.
;; Both are translated once, to data (so that they can be constants), and then interpreted. The
;; variables of a pattern are numbered; matching puts their values into a vector. The value of a variable
;; under an ellipsis is a list of values.
;;
;;   n               a pattern: anything, the value of variable n. A template: that value
;;   () and pairs    a list
;;   #(ignore)                      _
;;   #(literal id)                  an identifier that means the same
;;   #(datum d)                     a number, a string...
;;   #(vector p)                    a vector whose elements, as a list, match p; or a vector made from a list
;;   #(repeat p variables n after)  a pattern: p ... and then `after', which needs n elements
;;   #(repeat t variables after)    a template: the instances of t, and then `after'. The variables have as values
;;                                  the lists that are gone through
;;   #(append t variables after)    the same if t gives a list of instances itself, as in x ... ...
;;   #(insert x)                    a constant part, a syntax object: it gets the scope of the expansion

(define (tagged? x tag) (and (vector? x) (eq? (vector-ref x 0) tag)))

;; ---- Patterns ---------------------------------------------------------------------------------------

;; Translate pattern p, which stands in a place with the given set. Returns (pattern . variables), these as ((identifier
;; depth . number) ...): syntax objects, and the number of ellipses that they are under.
;; The predicates on identifiers get the identifier and the set of its place.
(define (translate-pattern p set literal? ellipsis? underscore?)
  (define variables '())
  (define (variable! x set depth)
    (let ((id (make-stx (bare x) (scopes-of x set))) (n (length variables)))
      (if (any (lambda (v) (same-name? (car v) '() id '())) variables) (r7rs-error "a variable appears twice in this pattern:" p))
      (set! variables (cons (cons id (cons depth n)) variables))
      n))
  (define (walk p set depth)
    (cond ((stx? p) (walk-datum p (stx-datum p) (join set (stx-scopes p)) depth))
          (else (walk-datum p p set depth))))
  (define (walk-datum id p set depth)    ; id: p, perhaps as an object
    (cond ((symbol? p)
           (cond ((literal? p set) (vector 'literal (make-stx p set)))
                 ((underscore? p set) '#(ignore))
                 ((ellipsis? p set) (r7rs-error "nothing before the ellipsis in a pattern:" p))
                 (else (variable! p set depth))))
          ((pair? p)
           (let ((next (after-ellipsis (cdr p) set ellipsis?)))
             (if next
                 (let* ((before (length variables)) (one (walk (car p) set (+ depth 1)))
                        (numbers (iota (- (length variables) before) before))
                        (after (walk (car next) (cdr next) depth)))
                   (vector 'repeat one numbers (pairs-in after) after))
                 (let ((a (walk (car p) set depth))) (cons a (walk (cdr p) set depth))))))
          ((null? p) '())
          ((vector? p) (vector 'vector (walk (vector->list p) set depth)))
          (else (vector 'datum p))))
  (let ((pattern (walk p set 0))) (cons pattern (reverse variables))))

;; If the list l starts with an ellipsis: (what follows it . its set), else #f.
(define (after-ellipsis l set ellipsis?)
  (let ((set (scopes-of l set)) (l (bare l)))
    (and (pair? l) (identifier? (car l)) (ellipsis? (bare (car l)) (scopes-of (car l) set)) (cons (cdr l) set))))

;; In a pattern after an ellipsis: how many elements will it need?
(define (pairs-in p) (if (pair? p) (+ 1 (pairs-in (cdr p))) (if (tagged? p 'repeat) (r7rs-error "two ellipses in one list of a pattern:" p) 0)))

;; Does the form x, in a place with the given set, match the pattern? Its parts go to the vector `values'.
(define (match! p x set values)
  (cond ((fixnum? p) (vector-set! values p (wrap x set)) #t)
        ((stx? x) (match! p (stx-datum x) (join set (stx-scopes x)) values))
        ((pair? p) (and (pair? x) (match! (car p) (car x) set values) (match! (cdr p) (cdr x) set values)))
        ((null? p) (null? x))
        (else
         (case (vector-ref p 0)
           ((ignore) #t)
           ((literal) (and (symbol? x) (same-identifier? (vector-ref p 1) '() x set)))
           ((repeat) (match-repeat! p x set values))
           ((vector) (and (vector? x) (match! (vector-ref p 1) (vector->list x) set values)))
           (else (r7:equal? (vector-ref p 1) x))))))

(define (match-repeat! p x set values)
  (define one (vector-ref p 1))
  (define variables (vector-ref p 2))
  (let loop ((x x) (set set) (more (- (elements-in x) (vector-ref p 3))) (found (map (lambda (v) '()) variables)))
    (cond ((stx? x) (loop (stx-datum x) (join set (stx-scopes x)) more found))
          ((> more 0)
           (and (match! one (car x) set values)
                (loop (cdr x) set (- more 1) (map (lambda (v l) (cons (vector-ref values v) l)) variables found))))
          ((< more 0) #f)
          (else
           (for-each (lambda (v l) (vector-set! values v (reverse l))) variables found)
           (match! (vector-ref p 4) x set values)))))
(define (elements-in x)
  (let loop ((x x) (n 0)) (cond ((pair? x) (loop (cdr x) (+ n 1))) ((stx? x) (loop (stx-datum x) n)) (else n))))

;; ---- Templates ------------------------------------------------------------------------------------------

;; Translate template t. (variable symbol set) gives (depth . number) for the variables of patterns, else #f.
;; (ellipsis? symbol set): is it one? (kept set): the scopes that an inserted part keeps.
(define (translate-template t set variable ellipsis? kept)
  ;; uses: the variables in what was translated last, as ((number . depth) ...)
  (define (walk t set ellipsis? k)       ; k gets the template and its uses
    (let ((set (scopes-of t set)) (t (bare t)))
      (cond ((symbol? t)
             (let ((v (variable t set)))
               (cond (v (k (cdr v) (list (cons (cdr v) (car v)))))
                     ((ellipsis? t set) (r7rs-error "an ellipsis with nothing before it in a template:" t))
                     (else (k (vector 'insert (make-stx t (kept set))) '())))))
            ((pair? t)
             (let ((escaped (and (identifier? (car t)) (after-ellipsis t set ellipsis?))))
               (if (and escaped (pair? (bare (car escaped))))               ; (... template)
                   (walk (car (bare (car escaped))) (scopes-of (car escaped) (cdr escaped)) (lambda (t set) #f) k)
                   (let ((next (after-ellipsis (cdr t) set ellipsis?)))
                     (if next
                         (walk (car t) set ellipsis?
                           (lambda (one uses) (repeated 'repeat one uses (car t) (car next) (cdr next) ellipsis? k)))
                         (walk (car t) set ellipsis?
                           (lambda (a uses-a)
                             (walk (cdr t) set ellipsis?
                               (lambda (d uses-d) (k (cons (folded a (car t) set) d) (append uses-a uses-d)))))))))))
            ((vector? t) (walk (vector->list t) set ellipsis? (lambda (l uses) (k (vector 'vector l) uses))))
            ((null? t) (k '() '()))
            (else (k (vector 'datum t) '())))))
  ;; `one' is followed by an ellipsis, perhaps by more. At this one we go through the variables that are deeper
  ;; than the ellipses further inside will use up.
  (define (repeated tag one uses form after set ellipsis? k)
    (let ((variables (delete-duplicates (map car (filter (lambda (u) (> (cdr u) 0)) uses))))
          (next (after-ellipsis after set ellipsis?)))
      (if (null? variables) (r7rs-error "nothing to repeat with this ellipsis in a macro:" form))
      (let ((uses (map (lambda (u) (cons (car u) (max 0 (- (cdr u) 1)))) uses)))
        (if next
            (repeated 'append (vector tag one variables '()) uses form (car next) (cdr next) ellipsis? k)
            (walk after set ellipsis? (lambda (after uses-after) (k (vector tag one variables after) (append uses uses-after))))))))
  ;; A list without variables is one constant. (Copied: its lines are not those of what is made from it.)
  (define (folded a t set)
    (define (constant? a) (or (null? a) (tagged? a 'insert) (tagged? a 'datum) (and (pair? a) (constant? (car a)) (constant? (cdr a)))))
    (define (value a) (cond ((null? a) '()) ((pair? a) (cons (value (car a)) (value (cdr a)))) (else (vector-ref a 1))))
    (if (and (pair? a) (constant? a)) (vector 'insert (make-stx (value a) '())) a))
  (walk t set ellipsis?
    (lambda (template uses)
      (if (any (lambda (u) (> (cdr u) 0)) uses) (r7rs-error "a pattern variable lacks its ellipsis in a macro:" t))
      template)))

;; Make a form from a template and the values of the variables. Inserted parts get the scope, if it is not #f.
(define (fill-template template values scope)
  (define last-set #f)                   ; most inserted parts have the same
  (define last-marked #f)
  (define (inserted x)
    (if (not scope) x
        (let ((set (stx-scopes x)))
          (when (not (eq? set last-set)) (set! last-set set) (set! last-marked (add-scope scope set)))
          (make-stx (stx-datum x) last-marked))))
  (define (fill t)
    (cond ((pair? t) (let ((a (fill (car t)))) (cons a (fill (cdr t)))))
          ((fixnum? t) (vector-ref values t))
          ((null? t) '())
          (else
           (case (vector-ref t 0)
             ((insert) (inserted (vector-ref t 1)))
             ((datum) (vector-ref t 1))
             ((vector) (list->vector (fill (vector-ref t 1))))
             (else
              (let* ((one (vector-ref t 1)) (tail (fill (vector-ref t 3))) (parts (instances one (vector-ref t 2))))
                (if (eq? (vector-ref t 0) 'repeat) (if (null? tail) parts (append parts tail)) (append (append-map (lambda (l) l) parts) tail))))))))
  ;; Go through the lists that the variables have as values.
  (define (instances one variables)
    (let ((lists (map (lambda (v) (vector-ref values v)) variables)))
      (if (fixnum? one) (car lists)
          (let loop ((ls lists) (result '()))
            (cond ((every pair? ls)
                   (for-each (lambda (v l) (vector-set! values v (car l))) variables ls)
                   (let ((x (fill one))) (loop (map cdr ls) (cons x result))))
                  ((every null? ls)
                   (for-each (lambda (v l) (vector-set! values v l)) variables lists)
                   (reverse result))
                  (else (r7rs-error "sequences of different lengths under an ellipsis:" (map length lists))))))))
  (fill template))
