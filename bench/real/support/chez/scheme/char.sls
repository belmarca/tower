(library (scheme char)
  (export char-alphabetic? char-numeric? char-whitespace? char-upcase char-downcase string-upcase string-downcase digit-value)
  (import (chezscheme))
  (define (digit-value c) (and (char<=? #\0 c #\9) (- (char->integer c) 48))))
