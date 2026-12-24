;; Section 6.11: exceptions
(import (scheme base) (scheme file) (scheme read) (check))

(check (call-with-current-continuation
        (lambda (k) (with-exception-handler (lambda (e) (k (list 'condition e))) (lambda () (+ 1 (raise 'an-error))))))
       => '(condition an-error))
(check (with-exception-handler
        (lambda (con) (cond ((string? con) 42) (else 0)))
        (lambda () (+ (raise-continuable "should be a number") 23)))
       => 65)
;; After a handler returns from raise, a secondary exception goes to the outer handler
(define trace '())
(define (note x) (set! trace (cons x trace)))
(check (guard (e (#t (note 'secondary) (reverse trace)))
         (with-exception-handler (lambda (e) (note e) 'ignored) (lambda () (raise 'oops) (note 'not-reached))))
       => '(oops secondary))
(check (guard (e (#t 'secondary)) (with-exception-handler (lambda (e) 'ignored) (lambda () (error "x")))) => 'secondary)
(check (guard (e (#t 'secondary)) (with-exception-handler (lambda (e) 'ignored) (lambda () (car 5)))) => 'secondary)
;; Within the handler, the outer one is in force
(check (with-exception-handler
        (lambda (e) (list 'outer e))
        (lambda () (with-exception-handler (lambda (e) (raise-continuable (list 'inner e))) (lambda () (raise-continuable 'x)))))
       => '(outer (inner x)))
(define (null-list? l)
  (cond ((pair? l) #f) ((null? l) #t) (else (error "null-list?: argument out of domain" l))))
(check (guard (e ((error-object? e) (list (error-object-message e) (error-object-irritants e)))) (null-list? 5))
       => '("null-list?: argument out of domain" (5)))
(check (guard (e (#t (error-object-irritants e))) (error "m" 1 "two" 'three)) => '(1 "two" three))
(check (guard (e (#t (error-object-irritants e))) (error "m")) => '())
(check (map error-object? (list 1 "error" 'error)) => '(#f #f #f))
(check (guard (e (#t (error-object? e))) (car 5)) => #t)
(check (guard (e (#t (string? (error-object-message e)))) (vector-ref (vector 1) 1)) => #t)
(check (guard (e (#t (error-object? e))) (undefined-variable)) => #t)
(check (guard (e (#t (error-object? e))) (raise 'x)) => #f)
(check (guard (e ((read-error? e) 'read) (#t 'other)) (read (open-input-string "(1 2"))) => 'read)
(check (guard (e ((file-error? e) 'file) (#t 'other)) (open-input-file "/no/such/file")) => 'file)
(check (guard (e (#t (list (read-error? e) (file-error? e)))) (error "x")) => '(#f #f))
(check (list (read-error? 5) (file-error? 'x)) => '(#f #f))
(check (guard (e ((begin (note 'test) #f) 1) ((symbol? e) (list e))) (raise 'sym)) => '(sym))
;; guard raises again, with raise-continuable, in the dynamic environment of the raise
(check (with-exception-handler
        (lambda (e) (* e 2))
        (lambda () (guard (e ((string? e) 'no)) (+ 1 (raise-continuable 21)))))
       => 43)
(define winds '())
(define (wind x) (set! winds (cons x winds)))
(check (begin
         (with-exception-handler
          (lambda (e) 0)
          (lambda ()
            (guard (e ((string? e) 'no)) (dynamic-wind (lambda () (wind 'in)) (lambda () (raise-continuable 'x)) (lambda () (wind 'out))))))
         (reverse winds))
       => '(in out in out))
;; guard and multiple values, and in a loop without growing the handler stack
(check (call-with-values (lambda () (guard (e (#t 1)) (values 1 2))) list) => '(1 2))
(check (let loop ((n 10000)) (if (= n 0) 'done (loop (guard (e (#t (- n 1))) (raise n))))) => 'done)
(finish)
