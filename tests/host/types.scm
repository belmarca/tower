;;; types.scm -- host calls: every type, in both directions, and every error.

(include "../lib/check.scm")

(host-declare (c "#include <math.h>" "#include <stdio.h>" "#include <string.h>"))

;; Make garbage, enough for several collections with small blocks.
(define (churn) (length (map (lambda (i) (make-string 100 i)) (iota 200))))

;;; ---------------------------------------------------------------- Integers

;; An identity function for each type, and its limits.
(define-macro (check-integers . l)
  `(begin
     ,@(append-map
        (lambda (e)
          (let ((type (car e)) (low (cadr e)) (high (caddr e)))
            (let ((f (symbol-append 'id- type)))
              `((define-host (,f (x ,type)) ,type (c "x"))
                (check (list (,f ,low) (,f ,high) (,f 0) (,f 1)) (list ,low ,high 0 1))
                ,@(if (= low -1152921504606846976) '() `((check-error (,f (- ,low 1)) ,(string-append "x is not of type " (symbol->string type)))))
                ,@(if (= high 1152921504606846975) '() `((check-error (,f (+ ,high 1)) ,(string-append "x is not of type " (symbol->string type)))))
                (check-error (,f 1.5) ": 1.5")
                (check-error (,f "1") ": \"1\"")))))
        l)))
(check-integers
 (int -2147483648 2147483647) (unsigned 0 4294967295)
 (int8 -128 127) (int16 -32768 32767) (int32 -2147483648 2147483647)
 (uint8 0 255) (uint16 0 65535) (uint32 0 4294967295)
 (long -1152921504606846976 1152921504606846975) (int64 -1152921504606846976 1152921504606846975)
 (ssize -1152921504606846976 1152921504606846975)
 (size 0 1152921504606846975) (uint64 0 1152921504606846975))

;; C can hold more than a fixnum.
(define-host (shifted (n int)) int64 (c "(int64_t)((uint64_t)1 << n)"))
(define-host (all-ones) uint64 (c "(UINT64_MAX)"))
(define-host-constant max-int int (c "INT_MAX"))
(check (shifted 59) 576460752303423488)
(check-error (shifted 60) "shifted: result does not fit in a fixnum: 1152921504606847000.0")
(check-error (shifted 63) "does not fit in a fixnum: -9223372036854776000.0")
(check-error (all-ones) "does not fit in a fixnum: 18446744073709552000.0")
(check max-int 2147483647)

;;; ---------------------------------------------------------------- Other numbers, booleans, characters

(define-host (hypotenuse (x double) (y double)) double (c "hypot"))
(define-host (half (x float)) float (c "x / 2"))
(define-host (scale (x double) (n int)) double (c "ldexp"))
(define-host (negate (x bool)) bool (c "!x"))
(define-host (next (c char)) char (c "c + 1"))
(define-host (next32 (c char32)) char32 (c "c + 1"))
(check (hypotenuse 3. 4.) 5.)
(check (hypotenuse 3 4) 5.)
(check (map hypotenuse '(3 5. 8) '(4 12 15.)) '(5. 13. 17.))
(check (list (half 3) (half .1)) '(1.5 .05000000074505806))
(check (list (scale 1. 1000) (scale 1. -1000) (scale 0. 5)) '(1.0715086071862673e301 9.332636185032189e-302 0.))  ; boxed
(check-error (hypotenuse 'a 1.) "hypotenuse: x is not of type double: a")
(check-error (hypotenuse 1. #f) "hypotenuse: y is not of type double: #f")
(check-error (apply hypotenuse (list 1.)) "wrong number of arguments")
(check (list (negate #t) (negate #f) (negate 0)) '(#f #t #f))
(check (if (negate #f) 'yes 'no) 'yes)
(check (list (next #\a) (next #\xFE) (next32 #\x3BA)) '(#\b #\xFF #\x3BB))
(check-error (next #\x100) "c is not of type char")
(check-error (next32 97) "c is not of type char32: 97")
(define (sum n) (let loop ((i 0) (s 0.)) (if (= i n) s (loop (+ i 1) (hypotenuse s (fixnum->flonum i))))))
(check (flonum->fixnum (+ .5 (* (sum 50) (sum 50)))) 40425)

;; What a handler sees.
(check (try (lambda () (hypotenuse 1. 'b)) (lambda (c) (list (condition-kind c) (condition-irritants c)))) '(hypotenuse (b)))

;;; ---------------------------------------------------------------- Bodies: a name, an expression, statements

(define-host (triple (x int)) int (c "int r = x;" "r *= 3;" "return r;"))
(define-host (semicolon? (s string)) bool (c "strchr(s, ';') || strchr(s, '\\'')"))
(define-host (many (a int) (b double) (c-d string) (d char) (e bytes) (f int) (g bool)) double
  (c "a + b + c_d[0] + d + e[0] + e_length + f + g"))
(define-host (nothing) void (c ""))
(check (triple 14) 42)
;; Names that would be the same in C, if the compiler took no care
(define-host (twice (s string)) int (c "2 * (int)strlen(s)"))
(define-host (twice_id (s string)) int (c "3 * (int)strlen(s)"))
(define-host (twice-id (s string)) int (c "4 * (int)strlen(s)"))
(check (list (twice "ab") (twice_id "ab") (twice-id "ab")) '(4 6 8))
(check (list (semicolon? "a;b") (semicolon? "ab") (semicolon? "'")) '(#t #f #t))
(check (many 1 .5 "A" #\B "C" 1000 #t) (+ 1 .5 65 66 67 1 1000 1))
(check-error (many 1 .5 "A" #\B "C" "D" #t) "many: f is not of type int: \"D\"")
(check (nothing) (void))
(define (local x) (define-host (cube (x double)) double (c "x * x * x")) (cube (+ x 1)))
(check (local 2) 27.)

;;; ---------------------------------------------------------------- Strings

(define-host (length-in-c (s string)) size (c "strlen"))
(define-host (length-or-minus-one (s (maybe string))) int (c "s ? (int)strlen(s) : -1"))
(define-host (same (s string)) string (c "s"))
(define-host (rest-from (s string) (c char)) (maybe string) (c "strchr"))
(define-host (copy (s string)) (owned string) (c "strdup"))
(define-host (null) string (c "0"))
(define strings (map (lambda (n) (make-string n (+ 65 (remainder n 26)))) (append (iota 80) '(1000 1024 100000 200000))))
(check (map length-in-c strings) (map string-length strings))
(for-each (lambda (s) (check (same s) s) (check (copy s) s)) strings)
(check (map (lambda (s) (churn) (rest-from s #\B)) '("aB" "ab" "123456B8")) '("B" #f "B8"))
(check (map length-or-minus-one '("" "abc" #f)) '(0 3 -1))
(check-error (length-in-c "a\0b") "s is not of type string")
(check-error (length-in-c #f) "s is not of type string: #f")
(check-error (length-or-minus-one 5) "s is not of type (maybe string): 5")
(check-error (null) "null: result is null, and its type does not allow it")

(define-host (sum-bytes (b bytes)) int (c "int s = 0; for (size_t i = 0; i < b_length; i++) s += b[i]; return s;"))
(define-host (fill! (b buffer) (x uint8)) void (c "memset(b, x, b_length)"))
(define-host (print-in-hex (n int)) string (c "static char s[30]; snprintf(s, sizeof s, \"%x\", n); return s;"))
(define-host (zeros (n int)) (owned bytes) (c "return (struct host_bytes){ calloc(1, n), n };"))
(define-host (no-bytes) (maybe bytes) (c "(struct host_bytes){ 0 }"))
(define-host (both (a (maybe bytes)) (b (maybe buffer))) size (c "(a ? a_length : 100) + (b ? b_length : 100)"))
(check (list (sum-bytes "") (sum-bytes "\x01;\0\x02;")) '(0 3))
(check (let ((b (make-string 5 0))) (fill! b 66) b) "BBBBB")
(check (print-in-hex 255) "ff")
(check (map (lambda (n) (string=? (zeros n) (make-string n 0))) '(0 1 8 3000 30000 1000000)) '(#t #t #t #t #t #t))
(check (no-bytes) #f)
(check (list (both "a" "bc") (both #f "bc") (both "a" #f)) '(3 102 101))
(check-error (sum-bytes 'a) "b is not of type bytes: a")

;; A lot of strings: collections happen while converting results.
(check (let loop ((i 0)) (cond ((= i 20000) #t)
                               ((not (string=? (same "some string of 24 bytes") "some string of 24 bytes")) i)
                               (else (loop (+ i 1)))))
       #t)

;;; ---------------------------------------------------------------- Several results

(define-host (split (x double)) (list (mantissa double) (exponent int)) (c "*mantissa = frexp(x, exponent)"))
(define-host (all-kinds (s string)) (list (a double) (b float) (c-d int64) (d bool) (e char) (f (maybe pointer)))
  (c "*a = 1e300; *b = .5; *c_d = strlen(s); *d = true; *e = 'e'; *f = NULL;"))
(define-host (too-large) (list (a int) (b uint64)) (c "*a = 1; *b = -1;"))
(check (split 100.) '(.78125 7))
(check (all-kinds "four") '(1e300 .5 4 #t #\e #f))
(check-error (too-large) "too-large: b does not fit in a fixnum")

;;; ---------------------------------------------------------------- Pointers and host types

(host-declare (c "static int live, releases;"
                 "struct counter { int n; struct counter *next; };"
                 "static void free_counter(struct counter *c) { live--; releases++; free(c); }"))
(define-host (live) int (c "(live)"))
(define-host-type counter (c "struct counter *") (release (c "free_counter")))
(define-host (new-counter (n int)) counter
  (c "struct counter *c = calloc(1, sizeof *c); c->n = n; live++; return c;"))
(define-host (counter-n (k counter)) int (c "k->n++"))
(define-host (counter-free (k (consumed counter))) int (c "int n = k->n; free_counter(k); return n;"))
(define-host (counter-same (k counter)) (borrowed counter) (c "k"))
(define-host (counter-null) counter (c "0"))
(define-host (counter-maybe (k (maybe counter))) (maybe (borrowed counter)) (c "k"))
(define-host-type other (c "FILE *"))
(define-host (standard-output) other (c "(stdout)"))
(define-host (address (p pointer)) pointer (c "p"))
(define-host (is-null (p (maybe pointer))) bool (c "!p"))

(define k (new-counter 5))
(check (list (counter? k) (counter? 5) (counter? (standard-output)) (host-value? k) (host-value? "k")) '(#t #f #f #t #f))
(check (list (counter-n k) (counter-n k) (counter-n (counter-same k))) '(5 6 7))
(check (= (host-address k) (host-address (address k)) (host-address (counter-same k))) #t)
(check (list (is-null k) (is-null #f) (counter-maybe #f) (counter-n (counter-maybe k))) '(#f #t #f 8))
(check-error (counter-n (standard-output)) "k is not of type counter: #<other address:")
(check-error (counter-n (address k)) "k is not of type counter: #<pointer")
(check-error (counter-n #f) "k is not of type counter: #f")
(check-error (counter-null) "counter-null: result is null")
(define-record fake address)
(check-error (address (make-fake 1000)) "p is not of type pointer")
(check-error (address 1000) "p is not of type pointer: 1000")

;; Released explicitly, by the host taking it over, or by the collector.
(check (counter-free k) 9)
(check (list (live) (host-released? k)) '(0 #t))
(check-error (counter-n k) "k has been released")
(check-error (counter-free k) "k has been released")
(check-error (address k) "p has been released")
(define k2 (new-counter 1))
(host-release! k2)
(host-release! k2)
(check (list (live) (host-released? k2)) '(0 #t))
(check-error (host-release! (standard-output)) "no release procedure")
(define kept (map new-counter (iota 100)))
(for-each new-counter (iota 1000))
(define (collect n) (if (> n 0) (begin (make-vector 100000 0) (churn) (collect (- n 1)))))
(let loop ((n 0)) (if (and (> (live) 100) (< n 300)) (begin (collect 10) (loop (+ n 1)))))
(check (<= 100 (live) 101) #t)          ; perhaps one is still on the stack
(check (map counter-n kept) (iota 100))

;;; ---------------------------------------------------------------- Structures

(host-declare (c "struct node { double x; int count; struct { bool on; } flags; struct node *next; void *data; };"))
(define-host-struct node (c "struct node") (x double) (count int) (is-on bool (c "flags.on")) (next node) (data pointer))
(define k3 (new-counter 3))
(define n1 (make-node 1.5 2 #t #f #f))
(define n2 (make-node 3 4 #f n1 k3))
(check (list (node? n1) (node-x n1) (node-count n1) (node-is-on n1) (node-next n1) (node-data n1)) '(#t 1.5 2 #t #f #f))
(check (list (node-x (node-next n2)) (= (host-address (node-data n2)) (host-address k3))) '(1.5 #t))
(set-node-x! n1 7)
(set-node-is-on! n1 #f)
(set-node-next! n2 #f)
(check (list (node-x n1) (node-is-on n1) (node-next n2)) '(7. #f #f))
(check-error (set-node-count! n1 "2") "value is not of type int")
(check-error (node-x k3) "it is not of type node")

;;; ---------------------------------------------------------------- Values as they are

(define-host (second (l any)) any (c "IS_PAIR(l) && IS_PAIR(CDR(l)) ? CAR(CDR(l)) : FALSE"))
(check (list (second '(1 (2) 3)) (second 5)) '((2) #f))

(finish)
