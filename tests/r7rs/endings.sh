#!/bin/sh
# How R7RS programs end, and what the compiler says about mistakes. Each test is
# a program with the output and exit status that we want. Prints what run.sh
# expects from a section. The programs run with `tower run'; those marked with x as
# executables, and with -x all of them.
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1
passed=0 failed=0 executables=$1
export OPT=-O0

ending() {                              # status output program [x]
    printf '%s\n' "$3" >e.scm
    if [ -n "$4$executables" ]; then
        rm -f e
        got=$({ timeout 300 "$root/bin/tower" --r7rs e.scm -o e && timeout 10 ./e; } 2>&1; echo "status $?")
    else
        got=$(timeout 60 "$root/bin/tower" run e.scm 2>&1; echo "status $?")
        # Here the last expression is a tail call: %main has no frame any more.
        set -- "$1" "$(printf '%s\n' "$2" | sed '/^  [0-9]* in %main$/d')" "$3"
    fi
    got=$(printf '%s\n' "$got" | sed 's/ (lib\/.*//')     # the lines of the library will change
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
  0 in main:f (e.scm:2): n = 1
  1 in main:f (e.scm:2): n = 2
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
  0 in %main' '(import (scheme base) (tower threads))
(thread-join (spawn (lambda () (error "no:" 1))))'
ending 70 'error: deadlock: all threads are waiting for each other
  0 in %wait-for-end
  1 in r7:thread-join
  2 in %main' '(import (scheme base) (tower threads))
(thread-join (spawn (lambda () (channel-receive! (new-channel)))))'
ending 65 'error: e.scm:2: bad syntax: ((receive x))' '(import (scheme base) (tower threads))
(select ((receive x)))'
# The names of (tower threads) are free if it is not imported.
ending 0 'mine 1' '(define (sleep x) (display "mine ") (display x) (newline))
(sleep 1)' x
# Without imports, everything is there.
ending 0 '(ab 3)' '(display (list (string-append "a" "b") (eval (quote (+ 1 2)) (interaction-environment))))
(newline)' x

printf '%s passed, 0 known deviations, %s failed\n' $passed $failed
[ $failed = 0 ]
