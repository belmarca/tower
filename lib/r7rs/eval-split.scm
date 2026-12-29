;;; eval-split.scm -- what the second file of --eval-on-demand has when it is itself in two (--eval-profile): in place of a procedure that the
;;; recorded evals did not call, one that brings the rest of the file (%eval-rest, its name) and calls what is then there under the name.
;;; And for the recording (--eval-record): what has been called is in %eval-ran.

(define (%eval-later name)
  (lambda arguments
    (%import-modules (list %eval-rest))
    (apply (symbol-value name) arguments)))

(define %eval-ran '())
(define (%eval-noted name f)
  (lambda arguments
    (let loop ((l %eval-ran))
      (cond ((null? l) (set! %eval-ran (cons name %eval-ran)))
            ((not (eq? (car l) name)) (loop (cdr l)))))
    (apply f arguments)))
