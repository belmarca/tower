;;; SRFI 2: and-let*. Without a body, the value is that of the last claw.

(define-library (srfi 2)
  (export and-let*)
  (import (scheme base))
  (begin
    (define-syntax and-let*
      (syntax-rules ()
        ((_ ()) #t)
        ((_ () body ...) (let () body ...))
        ((_ ((variable e))) e)
        ((_ ((e))) e)
        ((_ (variable)) variable)
        ((_ ((variable e) . claws) . body) (let ((variable e)) (if variable (and-let* claws . body) #f)))
        ((_ ((e) . claws) . body) (if e (and-let* claws . body) #f))
        ((_ (variable . claws) . body) (if variable (and-let* claws . body) #f))))))
