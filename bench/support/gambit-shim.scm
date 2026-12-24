;; What the programs need beyond tests/gambit/run.scm, to run them on the
;; Gambit interpreter without our library. Slow; only for checking results.

(define-macro (define-record name . fields)
  (let ((symbol (lambda parts
                  (string->symbol (apply string-append (map (lambda (p) (if (symbol? p) (symbol->string p) p)) parts))))))
    `(begin
       (define (,(symbol "make-" name) ,@fields) (%record ',name ,@fields))
       ,@(let loop ((l fields) (i 1))
           (if (null? l)
               '()
               `((define (,(symbol name "-" (car l)) r) (%record-ref r ,i))
                 (define (,(symbol "set-" name "-" (car l) "!") r v) (%record-set! r ,i v))
                 ,@(loop (cdr l) (+ i 1))))))))
