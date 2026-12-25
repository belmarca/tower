;; Continuations that only go down: core -> core, before lowering.
;;
;; In (call/cc (lambda (k) body)), if k can only be called while the call/cc has not returned, k need not be a continuation:
;; the runtime marks the place on the stack, and calling k cuts the stack there (rt_exit_to in runtime/c/control.c). So we
;; write (%exit-to (lambda (k) body) otherwise). This is sure if all that is done with k is
;;
;;   to call it;
;;   to test it;
;;   to give it to a known procedure, of the program or the library, that does no more with this parameter;
;;   to use it in a local procedure, if that is only called, or given on in the same way;
;;   to give it to call/cc or such, which calls it at once;
;;   to give it to (%downward x), which is x: with that, the library says that it calls x only while the call that made x waits.
;;
;; All else means that k may outlive its call: to return it, or put it into data or a variable, or give it to a procedure that we do not
;; know, or that may be replaced. If this were wrong somewhere, the call of k would be an error, not a wrong jump.
;; Continuations captured inside of body are no problem: their stack contains the mark.
;;
;; That is escape analysis as for closures on the stack (Steele, RABBIT, 1978, asks the same of procedures: do we know
;; all calls?), over several procedures. Bigloo and Common Lisp have a form for it: bind-exit, and block; there the programmer promises.

(define local-lambdas (make-table))      ; id of a local variable -> the lambda it is bound to
(define uses-found (make-table))         ; id -> what uses-of says: a parameter always has the same body

(define (use-exits x)                    ; x: an item of a program
  (for-each-lambda-binding (lambda (v e) (table-set! local-lambdas (var-id v) e)) x)
  (let walk ((x x))
    (match x
      (('let ((v e)) body)
       (let ((call (with-receiver (car (cadr x)) body)))
         (if call (walk call) (map-core walk x))))
      (('call ('global (? (lambda (op) (memq op '(call/cc %call/cc-or))) op)) ('lambda name (k) #f body source) . go-to)
       (let ((x (map-core walk x)))
         (if (and (runtime-procedure? op) (= (length go-to) (if (eq? op 'call/cc) 0 1)) (only-down? k body))
             (list 'call '(global %exit-to) (caddr x) (if (pair? go-to) (car go-to) ''#f))
             x)))
      (_ (map-core walk x)))))

(define (for-each-lambda-binding f x)
  (let walk ((x x))
    (if (and (pair? x) (memq (car x) '(let letrec)))
        (for-each (lambda (b) (if (and (lambda-form? (cadr b)) (not (assigned? (car b)))) (f (car b) (cadr b)))) (cadr x)))
    (for-each-core walk x)))

;; Is variable v, bound in body, only used as above? All variables that its value can reach must be.
(define (only-down? v body)
  (let ((seen '()))
    (let visit ((v v) (body body))
      (or (memq v seen)
          (begin
            (set! seen (cons v seen))
            (let ((uses (uses-of v body)))
              (and uses (every (lambda (use) (visit (car use) (cdr use))) uses))))))))

;; #f, or the variables that get the value of v, or a procedure that uses it, each with the body to look at: ((variable . body) ...)
(define (uses-of v body)
  (let ((known (table-ref uses-found (var-id v) 'unknown)))
    (if (not (eq? known 'unknown)) known
        (let ((uses (if (assigned? v) #f (find-uses v body))))
          (table-set! uses-found (var-id v) uses)
          uses))))

(define (find-uses v body)
  (call/cc
   (lambda (return)
     (define found '())
     (define (goes-to! p body) (set! found (cons (cons p body) found)))
     (define (user? x) (and (lambda-form? x) (core-any? (lambda (y) (eq? y v)) x)))
     (define (walk x)                    ; the value of x goes we do not know where
       (cond ((record? x) (if (eq? x v) (return #f)))
             ((user? x) (return #f))
             (else
              (case (car x)
                ((quote global lambda) #f)
                ((if) (if (not (eq? (cadr x) v)) (walk (cadr x))) (walk (caddr x)) (walk (cadddr x)))
                ((let letrec)
                 (for-each (lambda (b)
                             (cond ((eq? (cadr b) v) (goes-to! (car b) x))
                                   ((user? (cadr b)) (goes-to! (car b) x) (walk (list-ref (cadr b) 4)))
                                   (else (walk (cadr b)))))
                           (cadr x))
                 (walk (caddr x)))
                ((call)
                 (if (not (eq? (cadr x) v)) (walk (cadr x)))
                 (let loop ((args (cddr x)) (i 0))
                   (when (pair? args)
                     (cond ((eq? (car args) v) (given! (cadr x) i (length (cddr x))))
                           ((user? (car args)) (given! (cadr x) i (length (cddr x))) (walk (list-ref (car args) 4)))
                           (else (walk (car args))))
                     (loop (cdr args) (+ i 1)))))
                (else (for-each-core walk x))))))
     (define (given! f i n)              ; as argument i of n to f
       (if (not (or (self? f '%downward) (and (= i 0) (pair? f) (eq? (car f) 'global) (memq (cadr f) '(call/cc %call/cc-or %exit-to %call-at)))))
           (let ((e (cond ((record? f) (table-ref local-lambdas (var-id f) #f))
                          ((eq? (car f) 'global)
                           (let ((g (global-info (cadr f))))
                             (and (or (known-global? g) (global-linked? g)) (global-procedure? g) (global-value g))))
                          (else #f))))
             (if (and e (not (list-ref e 3)) (= (length (caddr e)) n))
                 (goes-to! (list-ref (caddr e) i) (list-ref e 4))
                 (return #f)))))
     (walk body)
     found)))
