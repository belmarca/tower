;;; A module whose macros expand to uses of regular expressions; for names.scm.
(export find-date find-late between dates-in)
(include-library "regexp")

(define date (regexp "(\\d+)-(\\d+)"))
(define (search rx s) (let ((m (regexp-search rx s))) (and m (match-text m))))
(define (dates-in s) (map match-text (regexp-matches date s)))

(define-macro (find-date s) `(search date ,s))
(define-macro (find-late pattern s) `(search (regexp (string-append ,pattern "")) ,s))
(define-macro (between pattern s) `(regexp-split (regexp ,pattern) ,s))
