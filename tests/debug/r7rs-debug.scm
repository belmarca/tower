;; The debugger for R7RS programs: see r7rs-debug.in
(import (scheme base) (scheme write) (scheme process-context) (scheme eval) (tower threads) (prefix (stack) stack:))

(define-record-type <row> (make-row name numbers) row? (name row-name) (numbers row-numbers))
(define-syntax for (syntax-rules (in) ((_ x in l body ...) (for-each (lambda (x) body ...) l))))
(define (sum l) (if (null? l) 0 (+ (car l) (sum (cdr l)))))
(define (report row)
  (stack:push! (row-name row))
  (display (row-name row)) (display ": ") (display (sum (row-numbers row))) (newline))

;; An interruption, as by control-C, while it computes
(define count 0)
(define main (current-thread))
(define (wait limit) (if (< count limit) (begin (set! count (+ count 1)) (wait limit)) count))
(define helper
  (spawn (lambda () (sleep 1/10) (thread-raise! main (string->symbol "enough")))))
(display (with-exception-handler (lambda (e) (raise-continuable (list e 'waiting))) (lambda () (wait 1000000000000))))
(newline)
(dynamic-wind
  (lambda () (display "start\n"))
  (lambda ()
    (for row in (list (make-row "a" '(1 1/2)) (make-row "b" (list 1 "five" 6)) (make-row "c" '())) (report row)))
  (lambda () (display "end\n")))
(display (eval '(car '()) (environment '(scheme base))))
