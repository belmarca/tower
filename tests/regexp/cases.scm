; What docs/REGEXP.md promises. Each pattern is a constant, and then again one that is known only at run time.
(use "dates.scm")
(include-library "regexp")
(include-library "regexp")               ; not twice
(define failures 0)
(define (check x value expected)
  (when (not (equal? value expected))
    (set! failures (+ failures 1))
    (print "FAILED: " x "\n  is        " value "\n  should be " expected)))
(define-macro (test expected x) `(check ',x ,x ,expected))
(define (same s) (string-append s ""))
(define (all rx s) (map match-text (regexp-matches rx s)))
(define-macro (finds pattern s expected . options)    ; all matches
  `(begin (check ,pattern (all (regexp ,pattern ,@options) ,s) ',expected) (finds-late ,pattern ,s ,expected ,@options)))
(define-macro (finds-late pattern s expected . options)         ; only at run time: gcc takes long for all of them
  `(check (list ,pattern 'at-run-time) (all (regexp (same ,pattern) ,@options) ,s) ',expected))
(define-macro (fails pattern . options)
  `(check ,pattern (call/cc (lambda (k) (with-handler (lambda (c) (k 'error)) (lambda () (regexp (same ,pattern) ,@options))))) 'error))

(finds "[0-9]+" "1 22 a333" ("1" "22" "333"))
(finds "a|ab" "abab" ("a" "a"))                       ; the first that matches, not the longest
(finds-late "ab|a" "aba" ("ab" "a"))
(finds-late "a+?b*?" "aab" ("a" "a"))
(finds-late "<.*>" "<a> <b>" ("<a> <b>"))
(finds "<.*?>" "<a> <b>" ("<a>" "<b>"))
(finds-late "a.c" "abc a\nc aéc a€c" ("abc" "aéc" "a€c"))
(finds-late "a.c" "abc aéc" ("abc") 'bytes)
(finds-late "[à-ý]+" "déjà vu" ("é" "à"))
(finds-late "[^a-z ]+" "déjà vu" ("é" "à"))
(finds "" "aé" ("" "" ""))
(finds "x*" "axxb" ("" "xx" "" ""))
(finds-late "^a|b$" "abab" ("a" "b"))
(finds-late "^.*$" "ab\ncd" ())
(finds-late "^.*$" "ab\ncd" ("ab" "cd") 'lines)
(finds-late "\\bto\\b" "to tomorrow into to" ("to" "to"))
(finds-late "error" "Error ERROR errör" ("Error" "ERROR") 'any-case)
(finds-late "[^k]" "kK\xe2;" () 'any-case)
(finds-late "\\d\\s\\w\\D\\S\\W" "1 a--." ("1 a--."))
(finds-late "a{2}b{1,2}c{0,}d{,1}{" "aabbd{" ("aabbd{"))
(finds-late "[]a-]+[^]a-]" "]a-b" ("]a-b"))
(finds-late "\\x41\\x{e9}\\.\\t" "Aé.\t" ("Aé.\t"))
(finds "\xff;" "a" ())
(for-each (lambda (s) (check s (all (regexp (same "(a*)*b")) s) (if (string-suffix? "b" s) (list s) '()))) '("aaaa" "aaab" "b" ""))

;; Groups
(define m (regexp-search (regexp "(\\w+)@(\\w+)(\\.\\w+)?") "to: ann@home"))
(test "ann@home" (match-text m))
(test '(4 12 4 7 8 12) (list (match-start m) (match-end m) (match-start m 1) (match-end m 1) (match-start m 2) (match-end m 2)))
(test #f (match-text m 3))
(test #f (match-start m 3))
(test #("abcd" 0 4 0 1 1 4 3 4) (regexp-search (regexp "(a|ab)(c|bc(d))") "abcd"))
(test #("abab" 0 4 2 4 #f #f) (regexp-search (regexp "(?:(ab)|(c))+") "abab"))

;; Where to start: ^ and \b look at all of the text.
(test #f (regexp-search (regexp "^b") "ab" 1))
(test #f (regexp-search (regexp "\\bb") "ab" 1))
(test #("ab" 1 2) (regexp-search (regexp "b" 'here) "ab" 1))
(test #f (regexp-search (regexp "b" 'here) "ab" 0))
(test #("ab" 2 2) (regexp-search (regexp "x*") "ab" 2))
(test 'error (call/cc (lambda (k) (with-handler (lambda (c) (k 'error)) (lambda () (regexp-search (regexp "a") "ab" 3))))))

;; Trees
(define tree '(seq start (group (+ digit)) (or "px" "%") (repeat 0 2 (set #\. (#\a #\c) "_")) end))
(define-macro (tree-constant) `(regexp ',(quote (seq start (group (+ digit)) (or "px" "%") (repeat 0 2 (set #\. (#\a #\c) "_")) end))))
(for-each (lambda (rx) (test '("12px._" "12") (let ((m (regexp-search rx "12px._"))) (list (match-text m) (match-text m 1)))))
          (list (regexp tree) (tree-constant)))
(test '("a.b") (all (regexp (list 'or (same "a.b") "x")) "aab a.b"))         ; a text in a tree is only a text

;; Replace and split
(test "on 14/3 and 1/5" (regexp-replace date "on 3-14 and 5-1" (lambda (m) (string-append (match-text m 2) "/" (match-text m 1)))))
(test "a-b-" (regexp-replace (regexp " +") "a  b " "-"))
(test "-a-é-" (regexp-replace (regexp "") "aé" "-"))
(test '("a" "b" "" "c") (regexp-split (regexp " *, *") "a , b,,c"))
(test '("") (regexp-split (regexp ",") ""))

;; Through a module, with one that it has made
(test '("3-14" "5-1") (dates "on 3-14 and 5-1"))
(test '("b" "b") (all (at-run-time "b") "abab"))

;; Mistakes
(fails "(a") (fails "a)") (fails "[a") (fails "*a") (fails "a**") (fails "a{3,2}") (fails "(?=a)") (fails "(a)\\1") (fails "\\q")
(fails "\\x{d800}") (fails "\\x4") (fails "[b-a]") (fails "a\\") (fails "a" 'no-such-option) (fails "(((a{100}){100}){100})")
(check '(a tree) (call/cc (lambda (k) (with-handler (lambda (c) (k 'error)) (lambda () (regexp (list 'foo "a")))))) 'error)

;; Linear: a way of matching that tries one thing after the other would take longer than the universe is old.
(define many (make-string 100000 97))
(finds "(a*)*b" many ()) (finds-late "(a|aa)+$b" many ()) (finds-late "(x+x+)+y" many ())
;; Too large to become code, so the constant is one whose states are made as needed, too.
(finds "(a|b)*a(a|b){12}" "bbabababababababac abab" ("bbabababababababa"))
;; There are more than 2^12 states here, made as needed.
(define (random-text n) (let ((s (make-string n 97))) (let loop ((i 0) (x 1)) (if (= i n) s (let ((x (modulo (+ (* x 1664525) 1013904223) 4294967296))) (byte-set! s i (+ 97 (modulo (quotient x 65536) 2))) (loop (+ i 1) x))))))
(test #f (regexp-search (regexp "(a|b)*a(a|b){12}c") (random-text 3000)))
;; The states of one regexp are shared by the threads that use it.
(let ((rx (regexp (same "(a|b)*a(a|b){6}c|b(a+)b{3}"))) (s (random-text 1000)))
  (let ((expected (regexp-matches (regexp (same "(a|b)*a(a|b){6}c|b(a+)b{3}")) s)))
    (test (map (lambda (i) expected) (iota 8)) (map thread-join (map (lambda (i) (spawn (lambda () (regexp-matches rx s)))) (iota 8))))))

(if (= failures 0) (print "all right"))
(exit (if (= failures 0) 0 1))
