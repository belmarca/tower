;; Evaluated procedures that are interrupted when they have just been called: they have done nothing yet, but backtraces show them.
;; To hit that moment, a thread holds interruptions back until there is one, and calls the procedure right after. That there is one
;; can be seen a moment before our processor is told (thread-raise! does it in this order), so we tell it ourselves.
(define (interrupted f . args)
  (let* ((held #f)
         (t (spawn (lambda ()
                     (%hold!)
                     (set! held #t)
                     (let wait () (if (not (thread-pending (current-thread))) (wait)))
                     (%poke (current-thread))
                     (%let-go!)
                     (+ 1 (apply f args))))))
    (let wait () (if (not held) (begin (thread-yield) (wait))))
    (thread-raise! t "enough")
    (try (lambda () (thread-join t)) (lambda (x) x))))

(define-record variable name)                ; what the expander uses for them
(define k (make-variable 'k)) (define x (make-variable 'x)) (define y (make-variable 'y))
(define (evaluated name params rest?)    ; (let ((k 7)) (lambda params (car k))), which would be an error
  (eval-core `(let ((,k (quote 7))) (lambda ,name ,params ,rest? (prim car ,k) #f))))
(interrupted (evaluated 'none '() #f))
(interrupted (evaluated 'two (list x y) #f) 'one 'two)
(interrupted (evaluated 'rest (list x y) #t) 'one 'two 'three)
(interrupted (evaluated 'all (list x) #t) 'one 'two)
(interrupted (lambda (compiled) (sleep compiled)) 1000)
