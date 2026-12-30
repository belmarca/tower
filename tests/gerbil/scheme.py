"""The names of R7RS that programs translated by convert.py may use as they are."""
import re

STANDARD = set("""* + - / < <= = > >= abs append assoc assq assv boolean? bytevector? car cdr caar cadr cdar cddr caddr cdddr cadddr ceiling char->integer char? char=? char<? char>=? char<=?
char-whitespace? char-upcase char-downcase char-alphabetic? char-numeric? close-input-port close-output-port close-port cons current-error-port current-input-port current-output-port
call-with-input-file call-with-output-file dynamic-wind eof-object? eof-object eq? eqv? error even? exact exact-integer? exit expt file-exists? floor for-each get-output-string inexact input-port? integer->char integer?
length list list->string list->vector list-copy list-ref list-tail list? make-string make-vector map max member memq memv min modulo negative? newline not null? number? odd? open-input-file
open-input-string open-output-file open-output-string output-port? pair? peek-char positive? procedure? quotient raise rational? read-char read-u8 real? remainder reverse round set-car!
set-cdr! string string->list string->number string->symbol string->utf8 string-append string-copy string-fill! string-for-each string-length string-map string-ref string-set! string<? string=? string>? string?
substring symbol->string symbol? truncate utf8->string vector vector->list vector-append vector-copy vector-copy! vector-fill! vector-for-each vector-length vector-map vector-ref vector-set! vector?
command-line exact? with-exception-handler write-char write-string write-u8 zero? apply""".split())

# Those that they do not use, but that are there: code that a program loads may.
OTHERS = set("""char-ci<=? char-ci<? char-ci=? char-ci>=? char-ci>? char-foldcase char-lower-case? char-upper-case? digit-value string-ci<=? string-ci<? string-ci=? string-ci>=? string-ci>?
string-downcase string-foldcase string-upcase caaar caadr cadar cdaar cdadr cddar caaaar caaadr caadar caaddr cadaar cadadr caddar cdaaar cdaadr cdadar cdaddr cddaar cddadr cdddar cddddr
delete-file open-binary-input-file open-binary-output-file with-input-from-file with-output-to-file command-line emergency-exit get-environment-variable get-environment-variables
binary-port? boolean=? bytevector bytevector-append bytevector-copy bytevector-copy! bytevector-length bytevector-u8-ref bytevector-u8-set! call-with-current-continuation call-with-port call-with-values
call/cc char-ready? close-port complex? denominator equal? error-object-irritants error-object-message error-object? even? exact-integer-sqrt features file-error? floor-quotient floor-remainder
floor/ flush-output-port gcd input-port-open? integer->char integer? lcm list-set! make-bytevector make-list make-parameter numerator open-input-bytevector open-output-bytevector get-output-bytevector
output-port-open? peek-u8 port? raise-continuable rationalize read-bytevector read-bytevector! read-error? read-line read-string square string->vector string-copy! string<=? string>=? symbol=?
textual-port? truncate-quotient truncate-remainder truncate/ u8-ready? values vector->string write-bytevector""".split())

# Those of (scheme base) among them
BASE = {n for n in STANDARD | OTHERS if not re.match(r"char-(ci|foldcase|downcase|upcase|alphabetic|numeric|whitespace|lower-case|upper-case)|digit-value|string-(ci|downcase|upcase|foldcase)|c[ad]{3,4}r\\Z|.*-file\\Z|"
                                                     r"file-exists|command-line|emergency-exit|exit|get-environment", n)}
