;;; Types for a small functional language: the algorithm of Hindley and Milner, with unification by mutation and levels
;;; for generalization. The terms are S-expressions: (fn (x ...) e), (let x e e), (letrec f e e), (if e e e), (f e ...).

(import (scheme base) (scheme char) (scheme write) (scheme cxr) (srfi 1) (srfi 69))

;;; ---- Types

;; A variable is free, or bound to another type.
(define-record-type type-variable
  (make-type-variable id level link)
  type-variable?
  (id variable-id)
  (level variable-level set-variable-level!)
  (link variable-link set-variable-link!))

(define-record-type type-constant
  (make-type-constant name arguments)
  type-constant?
  (name constant-name)
  (arguments constant-arguments))

;; for all variables: type
(define-record-type scheme (make-scheme variables type) scheme? (variables scheme-variables) (type scheme-type))

(define-record-type type-error (make-type-error message left right) type-error?
  (message type-error-message) (left type-error-left) (right type-error-right))

(define next-id 0)
(define level 0)

(define (fresh)
  (set! next-id (+ next-id 1))
  (make-type-variable next-id level #f))

(define int (make-type-constant 'int '()))
(define bool (make-type-constant 'bool '()))
(define text (make-type-constant 'string '()))
(define (list-of type) (make-type-constant 'list (list type)))
(define (pair-of a b) (make-type-constant '* (list a b)))
(define (arrow from to) (make-type-constant '-> (list from to)))
(define (arrows froms to) (fold-right arrow to froms))

;; The type itself, without the bound variables around it; shortens the chains.
(define (prune type)
  (if (and (type-variable? type) (variable-link type))
      (let ((target (prune (variable-link type))))
        (set-variable-link! type target)
        target)
      type))

;; Does the variable occur in the type? On the way, its level goes down to all others.
(define (occurs? variable type)
  (let ((type (prune type)))
    (cond ((eq? type variable) #t)
          ((type-variable? type)
           (set-variable-level! type (min (variable-level type) (variable-level variable)))
           #f)
          (else (any (lambda (argument) (occurs? variable argument)) (constant-arguments type))))))

(define (unify! a b)
  (let ((a (prune a)) (b (prune b)))
    (cond
     ((eq? a b) #t)
     ((type-variable? a)
      (when (occurs? a b)
        (raise (make-type-error "infinite type" a b)))
      (set-variable-link! a b))
     ((type-variable? b) (unify! b a))
     ((and (eq? (constant-name a) (constant-name b))
           (= (length (constant-arguments a)) (length (constant-arguments b))))
      (for-each unify! (constant-arguments a) (constant-arguments b)))
     (else (raise (make-type-error "cannot be the same" a b))))))

(define (generalize type)
  (let collect ((type type) (found '()) (k (lambda (found) (make-scheme found type))))
    (let ((type (prune type)))
      (cond ((type-variable? type)
             (k (if (and (> (variable-level type) level) (not (memq type found)))
                    (cons type found)
                    found)))
            (else
             (let loop ((arguments (constant-arguments type)) (found found))
               (if (null? arguments)
                   (k found)
                   (collect (car arguments) found (lambda (found) (loop (cdr arguments) found))))))))))

(define (instantiate scheme)
  (let ((new (map (lambda (variable) (cons variable (fresh))) (scheme-variables scheme))))
    (let copy ((type (scheme-type scheme)))
      (let ((type (prune type)))
        (cond ((assq type new) => cdr)
              ((type-variable? type) type)
              ((null? (constant-arguments type)) type)
              (else (make-type-constant (constant-name type) (map copy (constant-arguments type)))))))))

;;; ---- Inference

(define (monomorphic type) (make-scheme '() type))

(define (with-deeper-level thunk)
  (dynamic-wind
   (lambda () (set! level (+ level 1)))
   thunk
   (lambda () (set! level (- level 1)))))

(define (infer term env)
  (cond
   ((exact-integer? term) int)
   ((boolean? term) bool)
   ((string? term) text)
   ((symbol? term)
    (cond ((assq term env) => (lambda (binding) (instantiate (cdr binding))))
          (else (raise (make-type-error "unknown variable" term #f)))))
   (else
    (case (car term)
      ((fn)
       (let* ((names (cadr term))
              (types (map (lambda (name) (fresh)) names)))
         (arrows types
                 (infer (caddr term) (append (map (lambda (n t) (cons n (monomorphic t))) names types) env)))))
      ((let)
       (let ((type (with-deeper-level (lambda () (infer (caddr term) env)))))
         (infer (cadddr term) (cons (cons (cadr term) (generalize type)) env))))
      ((letrec)
       (let ((type (with-deeper-level
                    (lambda ()
                      (let* ((variable (fresh))
                             (type (infer (caddr term) (cons (cons (cadr term) (monomorphic variable)) env))))
                        (unify! variable type)
                        type)))))
         (infer (cadddr term) (cons (cons (cadr term) (generalize type)) env))))
      ((if)
       (unify! (infer (cadr term) env) bool)
       (let ((then (infer (caddr term) env)))
         (unify! then (infer (cadddr term) env))
         then))
      (else
       (let loop ((type (infer (car term) env)) (arguments (cdr term)))
         (if (null? arguments)
             type
             (let ((result (fresh)))
               (unify! type (arrow (infer (car arguments) env) result))
               (loop result (cdr arguments))))))))))

;;; ---- Printing

(define (type->string type)
  (let ((names '()) (out (open-output-string)))
    (define (name-of variable)
      (cond ((assq variable names) => cdr)
            (else
             (let* ((n (length names))
                    (letter (string (integer->char (+ (char->integer #\a) (modulo n 26)))))
                    (name (if (< n 26) letter (string-append letter (number->string (quotient n 26))))))
               (set! names (cons (cons variable name) names))
               name))))
    (define (write-type type nested?)
      (let ((type (prune type)))
        (cond
         ((type-variable? type) (write-string (name-of type) out))
         ((null? (constant-arguments type)) (write-string (symbol->string (constant-name type)) out))
         ((eq? (constant-name type) 'list)
          (write-char #\[ out)
          (write-type (car (constant-arguments type)) #f)
          (write-char #\] out))
         (else
          (when nested? (write-char #\( out))
          (write-type (car (constant-arguments type)) #t)
          (write-string (string-append " " (symbol->string (constant-name type)) " ") out)
          (write-type (cadr (constant-arguments type)) (not (eq? (constant-name type) '->)))
          (when nested? (write-char #\) out))))))
    (write-type type #f)
    (get-output-string out)))

(define (describe-error e)
  (string-append
   (type-error-message e) ": "
   (if (symbol? (type-error-left e))
       (symbol->string (type-error-left e))
       (string-append (type->string (type-error-left e)) " and " (type->string (type-error-right e))))))

;;; ---- What the programs can use

(define basis
  (let ((for-all (lambda (make)
                   (with-deeper-level (lambda () (let* ((a (fresh)) (b (fresh))) (make a b)))))))
    (map (lambda (entry) (cons (car entry) (generalize (cdr entry))))
         (list (cons '+ (arrows (list int int) int))
               (cons '- (arrows (list int int) int))
               (cons '* (arrows (list int int) int))
               (cons '< (arrows (list int int) bool))
               (cons '= (for-all (lambda (a b) (arrows (list a a) bool))))
               (cons 'nil (for-all (lambda (a b) (list-of a))))
               (cons 'cons (for-all (lambda (a b) (arrows (list a (list-of a)) (list-of a)))))
               (cons 'head (for-all (lambda (a b) (arrow (list-of a) a))))
               (cons 'tail (for-all (lambda (a b) (arrow (list-of a) (list-of a)))))
               (cons 'null (for-all (lambda (a b) (arrow (list-of a) bool))))
               (cons 'pair (for-all (lambda (a b) (arrows (list a b) (pair-of a b)))))
               (cons 'fst (for-all (lambda (a b) (arrow (pair-of a b) a))))
               (cons 'snd (for-all (lambda (a b) (arrow (pair-of a b) b))))
               (cons 'show (for-all (lambda (a b) (arrow a text))))
               (cons 'append (arrows (list text text) text))))))

(define definitions
  '((id (fn (x) x))
    (const (fn (x y) x))
    (compose (fn (f g x) (f (g x))))
    (flip (fn (f x y) (f y x)))
    (map (fn (f l) (if (null l) nil (cons (f (head l)) (map f (tail l))))))
    (foldr (fn (f z l) (if (null l) z (f (head l) (foldr f z (tail l))))))
    (foldl (fn (f z l) (if (null l) z (foldl f (f z (head l)) (tail l)))))
    (filter (fn (p l) (if (null l) l (if (p (head l)) (cons (head l) (filter p (tail l))) (filter p (tail l))))))
    (zip (fn (a b) (if (null a) nil (if (null b) nil (cons (pair (head a) (head b)) (zip (tail a) (tail b)))))))
    (concat (fn (a b) (foldr cons b a)))
    (reverse (foldl (flip cons) nil))
    (sum (foldl + 0))
    (range (fn (a b) (if (< a b) (cons a (range (+ a 1) b)) nil)))
    (church (fn (n f) (if (= n 0) id (compose f (church (- n 1) f)))))
    (curry (fn (f a b) (f (pair a b))))
    (uncurry (fn (f p) (f (fst p) (snd p))))
    (sort (fn (l) (if (null l) nil
                      (let small (filter (fn (x) (< x (head l))) (tail l))
                        (let large (filter (fn (x) (< (head l) x)) (tail l))
                          (concat (sort small) (cons (head l) (sort large))))))))
    (twice (fn (f) (compose f f)))
    (lift (fn (f a b) (map (uncurry f) (zip a b))))
    (s (fn (x y z) (x z (y z))))))

;; Types of all definitions, each of which can use those before.
(define (check-definitions definitions env)
  (let loop ((definitions definitions) (env env) (types '()))
    (if (null? definitions)
        (values env (reverse types))
        (let* ((name (caar definitions))
               (scheme (generalize (with-deeper-level
                                    (lambda () (infer (list 'letrec name (cadar definitions) name) env))))))
          (loop (cdr definitions) (cons (cons name scheme) env) (cons (cons name (scheme-type scheme)) types))))))

;;; ---- Random terms, most of them wrong

(define seed 4711)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define (pick l) (list-ref l (random (length l))))

(define (random-term depth names)
  (if (= depth 0)
      (case (random 6)
        ((0) (random 100))
        ((1) (= 0 (random 2)))
        ((2) "text")
        (else (pick names)))
      (case (random 8)
        ((0) (let* ((x (pick '(x y z w))) (body (random-term (- depth 1) (cons x names)))) (list 'fn (list x) body)))
        ((1) (let* ((x (pick '(u v)))
                    (e (random-term (- depth 1) names))
                    (body (random-term (- depth 1) (cons x names))))
               (list 'let x e body)))
        ((2) (let* ((then (random-term (- depth 1) names)) (else (random-term (- depth 1) names)))
               (list 'if (list '< (random 10) (random 10)) then else)))
        (else
         (let* ((f (pick names)) (a (random-term (- depth 1) names)))
           (if (= 0 (random 2)) (list f a) (list f a (random-term (quotient depth 2) names))))))))

(define (try term env)
  (guard (e ((type-error? e) (cons #f (describe-error e))))
    (cons #t (type->string (infer term env)))))

;; let-polymorphism that makes the type grow
(define (tower n)
  (let loop ((k n) (body 'f))
    (if (= k 0)
        (list 'let 'f '(fn (x) (pair x x)) body)
        (loop (- k 1) (list 'let 'f '(fn (x) (f (f x))) body)))))

(define (show . things) (for-each display things) (newline))

(define (main rounds terms)
  (let-values (((env types) (check-definitions definitions basis)))
    (for-each (lambda (entry) (show (car entry) " : " (type->string (cdr entry)))) types)
    (do ((k 1 (+ k 1))) ((= k rounds))
      (check-definitions definitions basis))
    (let ((messages (make-hash-table string=?)) (names (map car env)) (good 0) (longest ""))
      (do ((k 0 (+ k 1))) ((= k terms))
        (let ((result (try (random-term (+ 1 (random 4)) names) env)))
          (cond ((car result)
                 (set! good (+ good 1))
                 (when (> (string-length (cdr result)) (string-length longest)) (set! longest (cdr result))))
                (else
                 (hash-table-update!/default messages (cdr result) (lambda (n) (+ n 1)) 0)))))
      (show good " of " terms " terms have a type, the longest " longest)
      (show (hash-table-size messages) " different errors"))
    (show "tower: " (string-length (cdr (try (tower 3) env))))
    (show "omega: " (cdr (try '(fn (x) (x x)) env)))
    (show "level at the end: " level)))

(main 1500 150000)
