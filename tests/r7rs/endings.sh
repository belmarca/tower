#!/bin/sh
# How R7RS programs end, and what the compiler says about mistakes. Each test is
# a program with the output and exit status that we want. Prints what run.sh
# expects from a section.
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1
passed=0 failed=0

ending() {                              # status output program [option]
    printf '%s\n' "$3" >e.scm
    rm -f e
    got=$({ OPT=-O0 timeout 300 "$root/bin/tower" $4 e.scm -o e && timeout 10 ./e; } 2>&1; echo "status $?")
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
(f 2)'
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
# Without imports, everything is there.
ending 0 '(ab 3)' '(display (list (string-append "a" "b") (eval (quote (+ 1 2)) (interaction-environment))))
(newline)' --r7rs

printf '%s passed, 0 known deviations, %s failed\n' $passed $failed
[ $failed = 0 ]
