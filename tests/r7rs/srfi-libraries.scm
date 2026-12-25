;; Which SRFIs there are, and names of the core
(import (scheme base) (srfi 6) (srfi 9) (srfi 11) (srfi 16) (srfi 23) (srfi 39)
        (prefix (only (tower core) string-hash shift-left string-length) core:) (check))

(check (let-values (((a b) (values 1 2))) (list a b)) => '(1 2))
(check (get-output-string (open-output-string)) => "")
(check (let ((p (make-parameter 1))) (parameterize ((p 2)) (p))) => 2)
(check ((case-lambda ((a) 1) ((a b) 2)) 'x 'y) => 2)
(check-error (error "message" 1))
(check (cond-expand ((and srfi-1 srfi-6 (library (srfi 1)) (library (srfi 69))) 'yes) (else 'no)) => 'yes)
(check (cond-expand ((or srfi-0 (library (srfi 0)) (library (tower nothing))) 'yes) (else 'no)) => 'no)
(check (cond-expand ((library (tower core)) 'yes) (else 'no)) => 'yes)
(check (if (memq 'srfi-1 (features)) 'yes 'no) => 'yes)

(check (core:shift-left 1 4) => 16)
(check (core:string-length (string->utf8 "ß")) => 2)          ; strings are bytes there
(check (= (core:string-hash (bytevector 1 2)) (core:string-hash (bytevector 1 2))) => #t)

(finish)
