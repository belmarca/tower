;;; cond-expand with ,expression and with (compilation-target ...): compiled both to C and to WebAssembly by run.sh.
(define-library (which)
  (import (scheme base))
  (export in-library)
  (cond-expand
    ((compilation-target C) (begin (define (in-library) 'C)))
    ((compilation-target js) (begin (define (in-library) 'js)))
    (else (begin (define (in-library) 'neither)))))
(define-library (computed)
  (import (scheme base))
  (export chosen)
  (cond-expand
    (,(compilation-target? js) (begin (define chosen 'js)))
    (,(compilation-target? C) (begin (define chosen 'C)))
    (else (begin (define chosen 'neither))))
  (cond-expand
    (,(> (* 6 7) 41) (begin))
    (else (import (no such library)))))
;; A definition of one's own wins.
(define-library (own)
  (import (scheme base) (tower syntax))
  (export mine)
  (begin
    (define-for-syntax (compilation-target? x) (eq? x 'mine))
    (define mine (list (cond-expand (,(compilation-target? 'mine) #t) (else #f)) (cond-expand (,(compilation-target? 'C) #t) (else #f))))))
(import (scheme base) (scheme write) (scheme eval) (tower host) (tower syntax) (which) (computed) (own))

;; What is not chosen is not looked at: neither target could compile the other's procedure.
(cond-expand
  ((compilation-target js) (define-host (half (x double)) double (js "x / 2")))
  ((compilation-target C) (define-host (half (x double)) double (c "x / 2"))))

(define-syntax target
  (syntax-rules ()
    ((_ requirement) (cond-expand (requirement #t) (else #f)))))
;; A transformer is not compiled: it is interpreted, by us, who run as C.
(define-syntax while-expanding
  (lambda (form)
    (cond-expand
      ((compilation-target C) #''compiled)
      ((compilation-target (C)) #''interpreted)
      (else #''other))))

(define (show . l) (for-each (lambda (x) (write x) (display " ")) l) (newline))
(show (in-library) (half 3.0) (while-expanding))
(show (target (compilation-target C)) (target (compilation-target js)) (target (compilation-target wasm)))
(show (target (compilation-target js python)) (target (compilation-target python C)) (target (compilation-target python)) (target (compilation-target)))
(show (target (and (compilation-target js) (compilation-target wasm))) (target (not (compilation-target C))) (target (or (compilation-target c) (compilation-target python))))
(show (target (compilation-target (_))) (target (compilation-target (C))) (target (compilation-target (js))))
(define (evaluated requirement) (eval `(cond-expand (,requirement #t) (else #f)) (environment '(scheme base))))
(show (map evaluated '((compilation-target (_)) (compilation-target (C)) (compilation-target (js)) (compilation-target (wasm)) (compilation-target (js C)))))
(show (map evaluated '((compilation-target C) (compilation-target js))))

;; The comma: any expression, computed while we expand, so also with helpers for syntax; nothing after the first that holds.
(define-for-syntax (even-length? text) (even? (string-length text)))
(cond-expand
  (,(compilation-target? js) (define-host (twice (x double)) double (js "x * 2")))
  (,(compilation-target? C) (define-host (twice (x double)) double (c "x * 2"))))
(define-syntax holds
  (syntax-rules ()
    ((_ requirement) (cond-expand (requirement #t) (else #f)))))
(show chosen (twice 4.0) (cond-expand (,(even-length? "abc") 'even) (,(even-length? "ab") 'then) (,(car '()) 'never) (else 'no)))
(show (holds ,(compilation-target? C)) (holds ,(compilation-target? js)) (holds ,(compilation-target? wasm)) (holds ,(compilation-target? python)))
(show (holds (and ,(compilation-target? js) r7rs)) (holds (not ,(assv 2 '((1) (2))))) (holds (or ,#f (compilation-target C) ,(memq (current-compilation-target) '(js C)))))
(show (cond-expand (,#f 1) (else 2)) (eval '(cond-expand (,(compilation-target? C) 'C) (,(compilation-target? js) 'js)) (environment '(scheme base))))
(show mine)
