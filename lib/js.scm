;;; js.scm -- what programs for WebAssembly do with the answers of js bodies. docs/HOST-JS.md; the compiler's part is
;;; src/host-js.scm. Only the procedures that a program uses become a part of it.

;; A string of the core, which is bytes: in R7RS programs that name means another thing.
(define (%js-string? x) (string? x))

;; A promise is waited for as a file is, by its number, far above those of files: the loader answers poll_oneoff. So other threads run, and in a page the
;; page.
(define (%js-await number)
  (if (not (%js-settled? number))
      (begin (wait-for-input (+ #x1000000 number)) (%js-await number))))

;; Strings and bytes: JavaScript has kept them under a number, 0 for null. Threads may switch while we make room.
(define (%js-answer number)
  (if (eq? number 0)
      #f
      (let ((s (make-string (%js-length number) 0)))
        (%js-take! number s)
        s)))

;; Objects of JavaScript are host values: their address is the number of their slot there, 0 once released. This is the type that is anything; see
;; define-host-type for others.
(define %type:js (%record #t 'js '(address) (lambda (it) (%js-release it))))
(define (%js-any? x) (if (host-value? x) (not (host-released? x)) #f))
(define (%js-object? x type) (if (%record? x type) (not (eq? (%record-word x 1) 0)) #f))

;; What was thrown, where an error of a js body is: an object, or #f. Such a condition has one field more, which nothing else looks at and nothing prints.
(define (js-error-object c)
  (if (and (condition? c) (%js-carries? c)) (%record-word c 4) #f))

;; where: #(procedure). slot: of what has just been thrown. It was taken at once: another thread's call may throw too.
(define (%js-raise where slot)
  (let* ((object (%js-adopt slot (%record %type:js 0)))          ; #f for slot 0: a result of the wrong type, nothing was thrown
         (message (%js-answer (%js-message slot)))
         (name (vector-ref where 0))
         (text (string-append (symbol-name name) ": " message)))
    (raise (if object (%record %type:condition name text '() object) (make-condition name text '())))))
