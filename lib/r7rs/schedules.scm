;;; schedules.scm -- (tower schedules), only for `tower explore': lib/explore.scm for R7RS programs.

(define (r7:check-schedules thunk . options)
  (set! %outcome-text (lambda (c) (%exception->string c)))
  (set! %report-failure (lambda (t x) (%report-thread-error t x)))
  (let ((result (apply check-schedules thunk options)))
    (if (string? result) (utf8->text result) result)))
