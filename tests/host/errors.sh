# errors.sh -- included by run.sh: programs that must fail, and how.

# ---- Refused by the compiler

refused 'host type integer: unknown, in' <<'X'
(define-host (f (x integer)) int (c "f"))
X
refused 'void is only for results' <<'X'
(define-host (f (x void)) int (c "f"))
X
refused 'a callback cannot return a string' <<'X'
(define-host (f (g (function (int) string))) int (c "f"))
X
refused 'maybe needs a type of pointers or strings' <<'X'
(define-host (f (x (maybe int))) int (c "f"))
X
refused 'owned is for results' <<'X'
(define-host (f (x (owned string))) int (c "f"))
X
refused 'consumed is for parameters' <<'X'
(define-host (f (x (consumed pointer))) int (c "f"))
X
refused 'bad (if-escape value)' <<'X'
(define-host (f (g (function (int) int (if-escape "a")))) int (c "f"))
X
refused 'a parameter appears twice' <<'X'
(define-host (f (x int) (x int)) int (c "f"))
X
refused 'no body for the target `c'\' <<'X'
(define-host (f (x int)) int (js "x"))
X
refused 'expected blocking, calls-back or a body' <<'X'
(define-host (f (x int)) int quickly (c "x"))
X
refused '`any'\'' is not possible if the call blocks or calls back' <<'X'
(define-host (f (x any)) int blocking (c "f"))
X
refused 'this host type exists already' <<'X'
(define-host-type t (c "int *"))
(define-host-type t (c "int *"))
X
refused 'fields must be' <<'X'
(define-host-struct t (c "struct t") (name string))
X
# Errors of the C compiler are at the line of the program.
refused 'e.scm:3:' <<'X'
; line 1
; line 2
(define-host (f (x int)) int (c "x + undeclared"))
X
# The same in R7RS programs.
refused 'e.scm:3: host type integer: unknown, in' <<'X'
(import (scheme base) (tower host))

(define-host (f (x integer)) int (c "f"))
X
refused 'e.scm:4:' <<'X'
(import (scheme base) (tower host))
(define-host (g (x int)) int
  ; the line of the text
  (c "x + undeclared"))
X
refused 'e.scm:3: no body for the target' <<'X'
(import (scheme base) (tower host))
(define-syntax twice (syntax-rules () ((_ f) (define-host (f (x int)) int (js "x")))))
(twice g)
X
stops 70 'unbound variable: define-host' <<'X'
(import (scheme base))
(define-host (f (x int)) int (c "f"))
X
refused 'host code exists only at run time' <<'X'
(import (scheme base) (tower syntax) (tower host) (for-syntax (tower host)))
(begin-for-syntax (define-host (f (x int)) int (c "f")))
X

# ---- Ends of programs that cannot go on

stops 70 'hypot*: y is not of type double: a' <<'X'
(define-host (hypot* (x double) (y double)) double (c "x + y"))
(hypot* 1. 'a)
X
stops 70 'host-greet: name is not of type string: 5' <<'X'
(import (scheme base) (tower host))
(define-host (host-greet (name string)) void (c ";"))
(host-greet 5)
X
stops 70 'deadlock' <<'X'
(define-host (call (f (function () void))) void (c "f()"))
(call (lambda () (channel-receive! (new-channel))))
X
# A function pointer kept after the end of the call.
stops 70 'fatal: ' <<'X'
(host-declare (c "static int (*kept)(int);"))
(define-host (keep (f (function (int) int))) void (c "kept = f;"))
(define-host (use) int (c "kept(1)"))
(keep (lambda (x) x))
(use)
X
# A function that does not say it calls back.
stops 70 'calls-back' <<'X'
(define-for-host (twice (n int)) int (c "twice") (* n 2))
(define-host (f) int (c "twice(1)"))
(f)
X
# Used before its definition.
stops 70 'fatal: ' <<'X'
(define-host (f) int calls-back (c "extern int twice(int); return twice(1);"))
(f)
(define-for-host (twice (n int)) int (c "twice") (* n 2))
X
# From an OS thread that is not ours.
stops 70 'fatal: ' <<'X'
(host-declare (c "#include <pthread.h>" "static void *run(void *f) { ((void (*)(void))f)(); return NULL; }"))
(define-host (f (g (function () void))) void
  (c "pthread_t t; pthread_create(&t, NULL, run, (void *)g); pthread_join(t, NULL);"))
(f (lambda () 1))
X
# Crashes in C: which procedure it was, and what was printed before is there.
crash='(host-declare (c "#include <stdlib.h>" "static int down(int n) { volatile char a[999]; a[n % 999] = 1; return down(n + 1) + a[5]; }"))
(define-host (fine) int (c "return 1;"))
(define-host (poke (n int)) int (c "return *(volatile int *)(long)n = 5;"))
(define-host (slow (n int)) int blocking (c "return *(volatile int *)(long)n;"))
(define-host (deep (n int)) int (c "down"))
(define-host (stop) void (c "abort"))
(define-host (each (f (function () void))) void (c "f(); abort();"))
(fine)
(print "printed" " before")
(define file (open-output-file "'$tmp/file'"))
(write-string "to a file" file)'
crashes() {                             # status message expression
    echo "$crash $3" >"$tmp/crash.scm"
    try "$1" "error: $2 (" <"$tmp/crash.scm"
    grep -q '^printed before$' "$tmp/out" && grep -q '^to a file$' "$tmp/file" || fail "error $number: output is lost"
}
crashes 139 'segmentation fault, in or after the host procedure poke' '(poke 16)'
crashes 139 'segmentation fault, in or after the host procedure slow' '(slow 16)'
crashes 139 'segmentation fault, in or after the host procedure deep' '(deep 1)'
crashes 134 'abort, in or after the host procedure stop' '(stop)'
crashes 134 'abort, in or after the host procedure each' '(each (lambda () (fine)))'
crashes 139 'segmentation fault, in or after the host procedure poke' '(thread-join (spawn (lambda () (poke 16))))'
# The output of C is there even if we end by an error.
stops 70 'printed by C' <<'X'
(host-declare (c "#include <stdio.h>"))
(define-host (say (s string)) int (c "puts"))
(say "printed by C")
(car 1)
X
