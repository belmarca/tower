;;; gambit-syntax.sld -- the forms of Gambit that Scheme does not have, as macros, for code that a program loads or evaluates.
;;; Parameters after #!optional and #!rest, declarations, calls marked ##fast-call. What they mean is in Gambit's manual; the macros are ours.
;;; The reader of (gambit) gives objects for #!optional and the like; like keywords, they are constants for `eval'.
(define-library (gambit-syntax)
  (export lambda define declare include |##fast-call| |##meta-info| |##namespace| namespace c-declare c-initialize c-define-type c-lambda define-cond-expand-feature)
  (import (except (scheme base) define lambda include) (rename (only (scheme base) define lambda include) (define r7:define) (lambda r7:lambda) (include r7:include))
          (tower syntax) (only (tower core) record? %record-word))
  (begin
    ;; Is x the object called `name'? Macros run in a copy of (gambit) of their own, or none: so not by `eq?'. The first field is the name.
    (define-for-syntax mark?
      (r7:lambda (x name) (and (record? x) (equal? (%record-word x 1) name))))
    ;; (required optional rest): lists of parameters, those after #!optional as (name default); rest is a name or ()
    (define-for-syntax split-parameters
      (r7:lambda (parameters)
        (let loop ((l parameters) (required '()) (optional '()) (state 'required))
          (syntax-case l ()
            ((x . more)
             (let ((d (syntax->datum #'x)))
               (cond ((mark? d "#!optional") (loop #'more required optional 'optional))
                     ((mark? d "#!rest") (syntax-case #'more () ((rest) (list (reverse required) (reverse optional) #'rest))))
                     ((eq? state 'required) (loop #'more (cons #'x required) optional state))
                     (else (loop #'more required (cons (if (pair? d) #'x #'(x #f)) optional) state)))))
            (rest (list (reverse required) (reverse optional) #'rest))))))
    (define-for-syntax marked?
      (r7:lambda (parameters)
        (let loop ((l (syntax->datum parameters)))
          (and (pair? l) (or (mark? (car l) "#!optional") (mark? (car l) "#!rest") (loop (cdr l)))))))
    (define-syntax lambda
      (r7:lambda (x)
        (syntax-case x ()
          ((_ parameters . body)
           (if (marked? #'parameters)
               (with-syntax ((((required ...) optional rest) (split-parameters #'parameters)))
                 #'(r7:lambda (required ... . given) (take given optional rest . body)))
               #'(r7:lambda parameters . body))))))
    (define-syntax take
      (syntax-rules ()
        ((_ given ((x default) . more) rest . body)
         (let ((x (if (pair? given) (car given) default)) (left (if (pair? given) (cdr given) '()))) (take left more rest . body)))
        ((_ given () () . body) (if (null? given) (let () . body) (error "too many arguments:" given)))
        ((_ given () rest . body) (let ((rest given)) . body))))
    (define-syntax define
      (syntax-rules ()
        ((_ (name . parameters) . body) (r7:define name (lambda parameters . body)))
        ((_ name) (r7:define name #f))
        ((_ name value) (r7:define name value))))
    (define-syntax declare (syntax-rules () ((_ . any) (begin))))
    ;; Gambit's own macros are procedures here.
    (define-syntax include
      (r7:lambda (x)
        (syntax-case x ()
          ((_ "~~lib/_gambit#.scm") #'(begin))
          ((_ file ...) #'(r7:include file ...)))))
    (define-syntax |##namespace| (syntax-rules () ((_ . any) (begin))))
    (define-syntax namespace (syntax-rules () ((_ . any) (begin))))
    ;; C cannot be compiled while a program runs. As in Gambit for JavaScript, what is made of it only fails when it is called.
    (define-syntax c-declare (syntax-rules () ((_ . any) (begin))))
    (define-syntax c-initialize (syntax-rules () ((_ . any) (begin))))
    (define-syntax c-define-type (syntax-rules () ((_ . any) (begin))))
    (define-syntax define-cond-expand-feature (syntax-rules () ((_ . any) (begin))))
    (define-syntax c-lambda (syntax-rules () ((_ parameters result code) (r7:lambda l (error "a procedure in C, from a module that was loaded:" code)))))
    (define-syntax |##meta-info| (syntax-rules () ((_ . any) (begin))))
    (define-syntax |##fast-call| (syntax-rules () ((_ f x ...) (f x ...))))))
