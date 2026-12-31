;; Jumps with a constant to code that first tests it: they can go on where the test leads. IR -> IR, before `clean' in improve.scm.
;;
;; In (define (byte i) (if (< i end) (bytevector-u8-ref text i) 32)) and (if (digit? (byte i)) ... ...), the end of the text is no digit: of course, but in
;;
;;   (join j (c) (join yes () DIGIT (join no () OTHER (if (%fx<= '48 c) ... (goto no)))) ... (goto j '32))
;;
;; it is tested all the same. And worse, in DIGIT nobody knows any more that i < end, as there seems to be a way from (goto j '32). So:
;;
;;   1. (join j params (join k more rest next) body) is (join k more rest (join j params next body)), if `rest' does not mention the parameters.
;;   2. If what is left after j is small, and begins with a test of constants for (goto j '32), then that jump becomes a copy of it, which `specialize-types' decides.
;;
;; This is jump threading, as in GCC and others; for conditions in conditions, the front end does it already (`if' in lower.scm).

(define thread-limit 30)                 ; operations that are copied: most vanish, as those for numbers that are no fixnums
(define (thread-jumps t)
  (define constants (make-table))        ; ids of labels to which somebody jumps with a constant
  (define (find-constants! t)
    (case (car t)
      ((let) (find-constants! (cadddr t)))
      ((do) (find-constants! (caddr t)))
      ((call) (find-constants! (list-ref t 4)))
      ((if) (find-constants! (caddr t)) (find-constants! (cadddr t)))
      ((join) (find-constants! (cadddr t)) (find-constants! (list-ref t 4)))
      ((loop) (find-constants! (list-ref t 4)))
      ((goto) (if (any constant? (cddr t)) (table-set! constants (label-id (cadr t)) #t)))
      (else #f)))
  (define targets '())                   ; ((label params . after) ...), around here
  (define (thread t)
    (case (car t)
      ((let) (node4 'let (cadr t) (caddr t) (thread (cadddr t)) (cddddr t)))
      ((do) (node3 'do (cadr t) (thread (caddr t)) (cdddr t)))
      ((call) (node5 'call (cadr t) (caddr t) (cadddr t) (thread (list-ref t 4)) (cdr (cddddr t))))
      ((if) (let ((a (thread (caddr t)))) (node4 'if (cadr t) a (thread (cadddr t)) (cddddr t))))
      ((loop) (list 'loop (cadr t) (caddr t) (cadddr t) (thread (list-ref t 4))))
      ((join)
       (match t
         ((_ j params after body)
          (if (not (table-has? constants (label-id j))) (let ((after (thread after))) (list 'join j params after (thread body)))
              (let outside ((after after))
                (if (and (eq? (car after) 'join) (not (mentioned? params (cadddr after))))
                    (let ((rest (thread (cadddr after)))) (list 'join (cadr after) (caddr after) rest (outside (list-ref after 4))))
                    (let ((after (thread after)))
                      (if (and (<= (tail-size after) thread-limit) (first-test after)) (set! targets (cons (cons* j params after) targets)))
                      (list 'join j params after (thread body)))))))))
      ((goto)
       (let ((target (assq (cadr t) targets)))
         (if (not (and target (decided-by? (first-test (cddr target)) (cadr target) (cddr t)))) t
             (let ((copy (copy-code (cddr target) (cadr target) (cddr t) #f #f #f)))
               (set-label-uses! (cadr t) (- (label-uses (cadr t)) 1))
               (count-jumps! copy)
               (thread copy)))))
      (else t)))
  (find-constants! t)
  (set! mentions #f)
  (if (null? (table->list constants)) t (thread t)))

(define (mentioned? vars t) (and (pair? t) (not (eq? (car t) 'quote)) (or (any (lambda (x) (if (pair? x) (mentioned? vars x) (memq x vars))) t))))
(define (first-test t)                   ; the condition with which t begins, or #f
  (case (car t)
    ((join) (first-test (list-ref t 4)))
    ((if) (let ((c (cadr t))) (and (or (atom? c) (memq (car c) '(fixnum? flonum? eq? %fx= %fx< %fx> %fx<= %fx>=))) c)))
    (else #f)))
(define (decided-by? test params args)   ; are all operands constants, if the parameters are these?
  (define (known? a) (or (constant? a) (any (lambda (e) (and (eq? (car e) a) (constant? (cdr e)))) (map cons params args))))
  (if (atom? test) (known? test) (every known? (cdr test))))
(define (count-jumps! t)                 ; for new code
  (case (car t)
    ((let) (count-jumps! (cadddr t)))
    ((do) (count-jumps! (caddr t)))
    ((call) (count-jumps! (list-ref t 4)))
    ((if) (count-jumps! (caddr t)) (count-jumps! (cadddr t)))
    ((join) (count-jumps! (cadddr t)) (count-jumps! (list-ref t 4)))
    ((goto) (set-label-uses! (cadr t) (+ (label-uses (cadr t)) 1)))
    (else #f)))
