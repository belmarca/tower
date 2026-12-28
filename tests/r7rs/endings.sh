#!/bin/sh
# How R7RS programs end, and what the compiler says about mistakes. Each test is
# a program with the output and exit status that we want. Prints what run.sh
# expects from a section. The programs run with `tower run'; those marked with x as
# executables, and with -x all of them.
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1
passed=0 failed=0 executables=$1 limit=
export OPT=-O0

ending() {                              # status output program [x]
    printf '%s\n' "$3" >e.scm
    if [ -n "$4$executables" ]; then
        rm -f e
        got=$({ timeout 300 "$root/bin/tower" --tower e.scm -o e && timeout 10 $limit ./e; } 2>&1; echo "status $?")
    else
        got=$(timeout 60 "$root/bin/tower" run e.scm 2>&1; echo "status $?")
    fi
    # The lines of the library will change; the first executable has it compiled
    got=$(printf '%s\n' "$got" | sed 's/ (lib\/.*//; /^tower: compiling the library.*once$/d')
    if [ "$got" = "$2
status $1" ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        printf '  FAILED %s\n    expected %s, status %s\n    got      %s\n' "$3" "$2" "$1" "$got"
    fi
}

ending 3 'after' '(import (scheme base) (scheme process-context))
(dynamic-wind (lambda () #f) (lambda () (exit 3)) (lambda () (write-string "after\n")))'
ending 1 'before' '(import (scheme base) (scheme process-context))
(write-string "before\n")
(exit #f)'
ending 1 'x' '(import (scheme base) (scheme process-context))
(write-string "x\n")
(flush-output-port)
(dynamic-wind (lambda () #f) (lambda () (emergency-exit #f)) (lambda () (write-string "not printed")))'
ending 70 'error: it failed: "λ" (1 "a" #\b)
  0 in f (e.scm:2): n = 1
  1 in f (e.scm:2): n = 2
  2 in %main' '(import (scheme base))
(define (f n)
  (if (= n 0) (error "it failed:" "λ" (list 1 "a" #\b)) (+ n (f (- n 1)))))
(f 2)' x
ending 70 'error: uncaught exception: (1 "2")
  0 in %main' '(import (scheme base))
(raise (list 1 "2"))'
ending 65 'error: e.scm:2: bad syntax: (if)' '(import (scheme base))
(define (f) (if))'
ending 65 'error: e.scm:4: bad syntax: (if)' '(import (scheme base))
(define-syntax m (syntax-rules () ((_ x) (let ((y x)) (if)))))
(define (f)
  (m 1))'
ending 65 'error: e.scm:1: library not found: (no such library)' '(import (no such library))'
ending 65 'error: e.scm:2:1: end of file in the list that starts here' '(import (scheme base))
(let ((x 1)) (display x)'
# No memory left: the tests of guard, which need some, run after what we leave has been given up
limit="env TOWER_MEMORY=100"
ending 0 '(caught 1000)' '(import (scheme base) (scheme write))
(define (count n) (if (= n 0) 0 (+ 1 (count (- n 1)))))
(define (fill l) (+ 1 (fill (cons (make-vector 100 l) l))))
(write (guard (e ((= (count 100000) 100000) (list (quote caught) (count 1000)))) (guard (e ((begin (count 100000) #f) 0)) (fill (quote ())))))
(newline)' x
limit=
# Threads: any of them can end the program. Leaving runs only what that thread is inside of.
ending 4 'thread' '(import (scheme base) (scheme process-context) (tower threads))
(dynamic-wind
  (lambda () #f)
  (lambda ()
    (thread-join (spawn (lambda ()
      (dynamic-wind (lambda () #f) (lambda () (exit 4)) (lambda () (write-string "thread\n")))))))
  (lambda () (write-string "main\n")))'
ending 70 'error in thread: no: 1
error: no: 1
  0 in r7:thread-join
  1 in %main' '(import (scheme base) (tower threads))
(thread-join (spawn (lambda () (error "no:" 1))))'
ending 70 'error: deadlock: all threads are waiting for each other
  0 in %wait-for-end
  1 in r7:thread-join
  2 in %main' '(import (scheme base) (tower threads))
(thread-join (spawn (lambda () (channel-receive! (new-channel)))))'
ending 65 'error: e.scm:2: bad syntax: ((receive x))' '(import (scheme base) (tower threads))
(select ((receive x)))'
# What was written to a file is there after an error.
ending 70 'error: car: not a pair: 1
  0 in %main' '(import (scheme base) (scheme file))
(define port (open-output-file "kept.txt"))
(write-string "kept" port)
(car 1)'
ending 0 'kept' '(import (scheme base) (scheme file))
(write-string (read-line (open-input-file "kept.txt")))
(newline)'
# An error in a thread of parallel-map is reported once, with the frames of that thread.
ending 70 'error: car: not a pair: 1
  0 in first (e.scm:2)
  1 in lambda (e.scm:3)
  2 in %map1
  3 in %main' '(import (scheme base) (tower threads))
(define (first l) (if (null? l) (first (list 0)) (let ((x (car l))) (+ x (car x)))))
(for-each write-u8 (parallel-map (lambda (l) (+ 1 (first l))) (list (list 1))))'
# Warnings say where, errors use the names of the program.
ending 70 'e.scm:3: warning: unbound variable: missing
error: unbound variable: missing
  0 in f (e.scm:2)
  1 in %main' '(import (scheme base))
(define (f)
  (+ (missing 1) 1))
(+ 1 (f))'
# A forgotten import is named.
ending 70 'e.scm:2: warning: unbound variable, as (import (scheme write)) is missing: display
error: unbound variable: display
  0 in %main' '(import (scheme base))
(display 1)'
ending 70 'e.scm:2: warning: unbound variable, as (import (srfi 1)) is missing: iota
error: unbound variable: iota
  0 in %main' '(import (scheme base))
(iota 1)'
ending 70 'e.scm:2: warning: in the procedure that starts here, wrong number of arguments in call to g
error: wrong number of arguments: #<procedure g e.scm:4> takes 2 arguments (a b), got 1
  0 in g (e.scm:4)
  1 in f (e.scm:2)
  2 in %main' '(import (scheme base))
(define (f)
  (+ 1 (g 1)))
(define (g a b) (if (> a 0) (g (- a 1) b) b))
(+ 1 (f))'
# There are no syntax objects at run time
for how in '' x; do
ending 70 '#t
error: syntax objects exist only while a program is expanded: in transformers, and in define-for-syntax
  0 in f (e.scm:2)
  1 in %main' '(import (scheme base) (scheme write) (tower syntax))
(define (f x) (datum->syntax (syntax x) x))
(display (symbol? (gensym)))
(newline)
(f 5)' $how
done

# An error that no clause of a guard takes shows the frames of the body, and the procedure that has the guard.
ending 70 'error: car: not a pair: 5
  0 in inner (e.scm:2)
  1 in lambda (e.scm:5)
  2 in outer (e.scm:3)
  3 in %main' '(import (scheme base))
(define (inner x) (+ 1 (car x)))
(define (outer x)
  (guard (e ((symbol? e) 1))
    (list (inner x))))
(outer 5)'
ending 65 "error: e.scm:2: two variables with the name \`x' in (let ((x 1) (x 2)) x)" '(import (scheme base))
(let ((x 1) (x 2)) x)'
# The names of (tower threads) are free if it is not imported.
ending 0 'mine 1' '(define (sleep x) (display "mine ") (display x) (newline))
(sleep 1)' x
# Without imports, everything is there.
ending 0 '(ab 3)' '(display (list (string-append "a" "b") (eval (quote (+ 1 2)) (interaction-environment))))
(newline)' x

# Of a library, effects stay, with what they use; procedures that nobody uses are not compiled.
library='(define-library (test drop)
  (export used unused seen)
  (import (scheme base))
  (begin
    (define log (list 0))
    (define (effect! x) (set! log (cons x log)) x)
    (define counted (effect! 1))
    (define (used x) (if (= x 0) 0 (+ 2 (used (- x 1)))))
    (define (unused x) (used-by-unused x))
    (define (used-by-unused x) (vector x))
    (define (seen) log)
    (write-string "body ")))
(import (scheme base) (scheme write) (test drop))
(write (list (used 21) (seen)))
(newline)'
ending 0 'body (42 (1 0))' "$library"
ending 0 'body (42 (1 0))' "$library" x
# Mistakes in them are still found.
ending 0 'e.scm:6: warning: unbound variable: missing
e.scm:5: warning: in the procedure that starts here, wrong number of arguments in call to (test mistakes)two
1' '(define-library (test mistakes)
  (export unused two)
  (import (scheme base))
  (begin
    (define (unused x)
      (missing x) (list (two 1)))
    (define (two a b) (if (> a 0) (two (- a 1) b) b))))
(import (scheme base) (scheme write) (test mistakes))
(display 1)
(newline)'
printf '%s\n' "$library" >e.scm
if "$root/bin/tower" --tower e.scm -c -o e.c && grep -q "(test drop)used" e.c && ! grep -q 'unused' e.c
then passed=$((passed + 1)); else failed=$((failed + 1)); echo '  FAILED: what is compiled of a library'; fi

# In the REPL the evaluator runs the code of our SRFIs, with all primitives that it uses.
if [ "$(printf '%s\n' '(import (scheme base) (srfi 69) (srfi 151))' '(define t (make-hash-table))' '(hash-table-set! t "a" 5)' \
        '(list (hash-table-ref/default t "a" 0) (bitwise-xor 5 1) (arithmetic-shift 1 4))' | "$root/bin/tower" --tower 2>&1 | grep -o '(5 .*')" = '(5 4 16)' ]
then passed=$((passed + 1)); else failed=$((failed + 1)); echo '  FAILED: SRFIs in the REPL'; fi

# SRFIs: a library of the program itself goes before ours; mistakes have the same place wherever we are installed.
mkdir -p srfi
printf '%s' '(define-library (srfi 6) (export mine) (import (scheme base)) (begin (define mine 1)))' >srfi/6.sld
ending 0 '(1 (2 3))' '(import (scheme base) (scheme write) (srfi 6) (srfi 1) (scheme eval))
(write (list mine (eval (quote (receive l (values 2 3) l)) (environment (quote (scheme base)) (quote (srfi 8))))))
(newline)'
rm -r srfi
ending 70 'error: remove: not a proper list, at its end is 5
  0 in (srfi 1)remove
  1 in %main' '(import (scheme base) (srfi 1))
(delete 1 5)'
# Loops that capture their stack each time need no memory for that: no continuation leads to the one before.
export TOWER_MEMORY=64
ending 0 '2000000' '(import (scheme base) (scheme write))
(define (f) (guard (e (#t 1)) 2))
(define (loop i n) (if (= i 0) n (loop (- i 1) (+ n (f)))))
(write (loop 1000000 0))
(newline)' x
ending 0 '1000000' '(import (scheme base) (scheme write))
(define (f) (call/cc (lambda (k) (+ 1 (call/cc (lambda (j) (if (procedure? k) (j 0) 0)))))))
(define (loop i n) (if (= i 0) n (loop (- i 1) (+ n (f)))))
(write (loop 1000000 0))
(newline)' x
unset TOWER_MEMORY

printf '%s passed, 0 known deviations, %s failed\n' $passed $failed
[ $failed = 0 ]
