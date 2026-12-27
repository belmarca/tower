;; The derived forms of R7RS that syntax-rules can express, mostly as in section
;; 7.3 of the report. They live in the base module of src/r7rs.scm: a free name
;; is a form of that file, a standard procedure, or a global of lib/r7rs/ if it
;; starts with %. The other derived forms are written as procedures there.

(define r7rs-syntax
  '((define-syntax and
      (syntax-rules ()
        ((_) #t)
        ((_ test) test)
        ((_ test1 test2 ...) (if test1 (and test2 ...) #f))))

    (define-syntax or
      (syntax-rules ()
        ((_) #f)
        ((_ test) test)
        ((_ test1 test2 ...) (let ((x test1)) (if x x (or test2 ...))))))

    (define-syntax when
      (syntax-rules ()
        ((_ test body1 body2 ...) (if test (begin body1 body2 ...)))))

    (define-syntax unless
      (syntax-rules ()
        ((_ test body1 body2 ...) (if test (if #f #f) (begin body1 body2 ...)))))

    (define-syntax cond
      (syntax-rules (else =>)
        ((_ (else body1 body2 ...)) (begin body1 body2 ...))
        ((_ (test => receiver)) (let ((x test)) (if x (receiver x))))
        ((_ (test => receiver) clause1 clause2 ...)
         (let ((x test)) (if x (receiver x) (cond clause1 clause2 ...))))
        ((_ (test)) test)
        ((_ (test) clause1 clause2 ...) (or test (cond clause1 clause2 ...)))
        ((_ (test body1 body2 ...)) (if test (begin body1 body2 ...)))
        ((_ (test body1 body2 ...) clause1 clause2 ...)
         (if test (begin body1 body2 ...) (cond clause1 clause2 ...)))))

    (define-syntax let*
      (syntax-rules ()
        ((_ () body1 body2 ...) (let () body1 body2 ...))
        ((_ (binding) body1 body2 ...) (let (binding) body1 body2 ...))
        ((_ (binding1 binding2 ...) body1 body2 ...)
         (let (binding1) (let* (binding2 ...) body1 body2 ...)))))

    (define-syntax do
      (syntax-rules ()
        ((_ ((var init step ...) ...) (test result ...) command ...)
         (let loop ((var init) ...)
           (if test
               (begin (if #f #f) result ...)
               (begin command ... (loop (do "step" var step ...) ...)))))
        ((_ "step" x) x)
        ((_ "step" x y) y)))

    (define-syntax let*-values
      (syntax-rules ()
        ((_ () body1 body2 ...) (let () body1 body2 ...))
        ((_ ((formals init) binding ...) body1 body2 ...)
         (call-with-values (lambda () init)
           (lambda formals (let*-values (binding ...) body1 body2 ...))))))

    (define-syntax delay
      (syntax-rules ()
        ((_ e) (%delay-force (lambda () (%eager e))))))

    (define-syntax delay-force
      (syntax-rules ()
        ((_ e) (%delay-force (lambda () e)))))

    (define-syntax parameterize
      (syntax-rules ()
        ((_ ((parameter value)) body1 body2 ...)
         (%parameterize-one parameter value (lambda () body1 body2 ...)))
        ((_ ((parameter value) ...) body1 body2 ...)
         (%parameterize (list (cons parameter value) ...) (lambda () body1 body2 ...)))))

    (define-syntax guard
      (syntax-rules ()
        ((_ (var clause ...) body1 body2 ...)
         (%exit-to (lambda (k) (%guarded k (%downward (lambda () body1 body2 ...)) (%downward (lambda (var) (chosen-clause clause ...))))) #f))))

    (define-syntax chosen-clause          ; what is to be done: a thunk, or #f; see `%guarded' in lib/r7rs/control.scm
      (syntax-rules (else =>)
        ((_) #f)
        ((_ (else body1 body2 ...)) (%downward (lambda () body1 body2 ...)))
        ((_ (test => receiver) clause ...) (let ((x test)) (if x (%downward (lambda () (receiver x))) (chosen-clause clause ...))))
        ((_ (test) clause ...) (let ((x test)) (if x (%downward (lambda () x)) (chosen-clause clause ...))))
        ((_ (test body1 body2 ...) clause ...) (if test (%downward (lambda () body1 body2 ...)) (chosen-clause clause ...)))))

    ;; Of (tower threads); `select' is in src/r7rs.scm.
    (define-syntax future
      (syntax-rules () ((_ body1 body2 ...) (spawn (lambda () body1 body2 ...)))))

    (define-syntax parallel
      (syntax-rules () ((_ e ...) (map thread-join (list (future e) ...)))))

    (define-syntax with-mutex
      (syntax-rules () ((_ m body1 body2 ...) (%call-with-mutex m (lambda () body1 body2 ...)))))

    ;; Of (tower time)
    (define-syntax time
      (syntax-rules () ((_ e) (%timed (lambda () e) (lambda () (write 'e (current-error-port)))))))

    ;; Of (tower specialize)
    (define-syntax specialized (syntax-rules () ((_ e) e)))
    (define-syntax as-known (syntax-rules () ((_ e) e)))
    (define-syntax as-unknown (syntax-rules () ((_ e) e)))
    (define-syntax as-named (syntax-rules () ((_ name e) e)))

    (define-syntax with-syntax            ; of (tower syntax)
      (syntax-rules ()
        ((_ ((pattern e) ...) body1 body2 ...)
         (syntax-case (list e ...) () ((pattern ...) (let () body1 body2 ...))))))))
