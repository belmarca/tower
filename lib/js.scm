;;; js.scm -- what programs for WebAssembly do with the answers of js bodies. docs/HOST-JS.md; the compiler's part is
;;; src/host-js.scm. Only the procedures that a program uses become a part of it.

;; A string of the core, which is bytes: in R7RS programs that name means another thing.
(define (%js-string? x) (string? x))

;; Strings and bytes: JavaScript has kept them under a number, 0 for null. Threads may switch while we make room.
(define (%js-answer number)
  (if (eq? number 0)
      #f
      (let ((s (make-string (%js-length number) 0)))
        (%js-take! number s)
        s)))

;; where: #(procedure). number: of the message of what has just been thrown. It was taken at once: another thread's call may throw too.
(define (%js-raise where number)
  (let* ((message (%js-answer number))
         (name (vector-ref where 0)))
    (raise (make-condition name (string-append (symbol-name name) ": " message) '()))))
