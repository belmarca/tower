"""The names of R7RS that programs translated by convert.py may use as they are."""
STANDARD = set("""* + - / < <= = > >= abs append assoc assq assv boolean? bytevector? car cdr caar cadr cdar cddr caddr cdddr cadddr ceiling char->integer char? char=? char<? char>=? char<=?
char-whitespace? char-upcase char-downcase char-alphabetic? char-numeric? close-input-port close-output-port close-port cons current-error-port current-input-port current-output-port
call-with-input-file call-with-output-file dynamic-wind eof-object? eof-object eq? eqv? error even? exact exact-integer? exit expt file-exists? floor for-each get-output-string inexact input-port? integer->char integer?
length list list->string list->vector list-copy list-ref list-tail list? make-string make-vector map max member memq memv min modulo negative? newline not null? number? odd? open-input-file
open-input-string open-output-file open-output-string output-port? pair? peek-char positive? procedure? quotient raise rational? read-char read-u8 real? remainder reverse round set-car!
set-cdr! string string->list string->number string->symbol string->utf8 string-append string-copy string-fill! string-for-each string-length string-map string-ref string-set! string<? string=? string>? string?
substring symbol->string symbol? truncate utf8->string vector vector->list vector-append vector-copy vector-copy! vector-fill! vector-for-each vector-length vector-map vector-ref vector-set! vector?
with-exception-handler write-char write-string write-u8 zero? apply""".split())
