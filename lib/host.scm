;;; host.scm -- values that belong to the host.
;;;
;;; A value of a type made by `define-host-type' (docs/HOST.md) is a record with
;;; one field, the address of something in the host's memory. The address is 0
;;; once the value has been released. The descriptor of such a type is itself a
;;; record of type #t, instead of #f for those of define-record:
;;;
;;;     [#t name (address) release]     release: a procedure, or #f

;; The type that accepts all the others.
(define %type:pointer (%record #t 'pointer '(address) #f))

(define (%host-type? type) (if (record? type) (eq? (%record-ref type 0) #t) #f))
(define (host-value? x) (if (record? x) (%host-type? (%record-ref x 0)) #f))

;; As a fixnum, for comparing and printing.
(define (host-address x)
  (if (host-value? x) (%record-word x 1) (%trap 'host-address x #f)))

(define (host-released? x) (eq? (host-address x) 0))

;; Release x now rather than when nobody refers to it anymore. Doing it again has
;; no effect.
(define (host-release! x)
  (if (not (host-released? x))
      (let ((release (%record-word (%record-ref x 0) 3)))
        (if release
            (release x)
            (error "host-release!: this type has no release procedure:" x)))))

;;; ---------------------------------------------------------------- Errors

;; Conditions for the traps of host calls. `where' is #(procedure part type), part
;; being the name of a parameter, or `result', or a phrase like "result of f".
(define (%host-condition op value where)
  (define (text x) (with-output-to-string (lambda () (display x))))
  (let ((procedure (vector-ref where 0)) (type (text (vector-ref where 2))))
    (define (condition message . irritants)
      (make-condition procedure
                      (string-append (text procedure) ": " (text (vector-ref where 1)) message)
                      irritants))
    (case op
      ((host-null) (condition " is null, and its type does not allow it"))
      ((host-overflow) (condition " does not fit in a fixnum:" value))
      (else
       (if (and (host-value? value) (host-released? value))
           (condition " has been released:" value)
           (condition (string-append " is not of type " type ":") value))))))
