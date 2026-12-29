;;; A module of tests/wasm/modules.scm that uses another one, modules/side.scm
(import (scheme base) (scheme write))
(define constant '(second "text" a))                                    ; the same name as in side.scm: it takes its place
(define (second-check)
  (churn 1000000)
  (display (list (side-procedure 1) (side-square 12) constant (eq? (car (cddr constant)) 'a) state))
  (newline))
