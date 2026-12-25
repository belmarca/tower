#!/bin/sh
# The command bin/tower, as people use it: mistakes in its arguments, in programs
# and in what is around them must give a message that helps.
#
#     run.sh
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
PATH=$root/bin:$PATH
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1
failed=0 number=0

# Run a command: does it end with this status, and is this in what it prints?
try() {                                 # status text command...
    status=$1 text=$2; shift 2; number=$((number + 1))
    timeout 600 "$@" >out 2>&1 </dev/null
    got=$?
    [ $got = "$status" ] && { [ -z "$text" ] || grep -qF -- "$text" out; } && return
    failed=$((failed + 1)); echo "FAILED: $*: status $got, expected $status and: $text"; head -20 out
}
program() { cat >"$1"; }

program one.scm <<'END'
(print "one")
END

# ---- Arguments
try 0  'tower run prog.scm arg'       tower --help
try 64 'cannot read nosuch.scm'       tower nosuch.scm -o x
try 64 'cannot read nosuch.scm'       tower run nosuch.scm
try 64 'is a directory'               tower run .
try 64 'usage: tower run'             tower run
try 64 'unknown option --nosuch'      tower --nosuch one.scm
try 64 'unknown option --nosuch'      tower run --nosuch
try 64 'usage: tower record'          tower record
try 64 'cannot read nosuch.scm'       tower record -s 1 nosuch.scm
try 64 'usage: tower replay'          tower replay
try 64 'cannot read nosuch.replay'    tower debug --replay nosuch.replay
try 64 'usage: tower explore'         tower explore
try 64 '-o needs'                     tower one.scm -o
try 64 'which program?'               tower -o x
try 64 'one program at a time'        tower one.scm two.scm
try 64 'cannot write in /nonexistent' tower one.scm -o /nonexistent/x
try 65 'cannot write file'            tower one.scm -c -o /nonexistent/x.c
try 70 'make a directory in /nonexistent' env TMPDIR=/nonexistent tower debug one.scm
try 0  'SEGMENT'                      tower one.scm -c

# A file next to the program that has the name of our C code is not ours.
echo 'precious' >one.c
try 0 '' tower one.scm -o one
try 0 one ./one
try 0 precious cat one.c

# Compiled separately, or as a whole if somebody asks for it; (hide-program) does.
try 0 '' tower --whole one.scm -o whole
try 0 one ./whole
[ $(($(wc -c <whole) * 10)) -lt $(($(wc -c <one) * 11)) ] || { failed=$((failed + 1)); echo "FAILED: --whole is larger"; }
try 0 '' tower -s one.scm -o separate                   # the default had to be asked for once
try 0 '' cmp one separate
program hides.scm <<'END'
(define shown 1)
(hide-program)
(define hidden 2)
(print (symbol-bound? 'shown) " " (symbol-bound? 'hidden) " " (+ shown hidden))
END
try 0 '' tower hides.scm -o hides
try 0 '#t #f 3' ./hides

# Executables contain only what they need of the library: docs/RUNTIME.md. Variables found by name are needed.
program all.scm <<'END'
(export-library)
(print "all")
END
tower all.scm -o all
smaller() { [ "$(wc -c <"$1")" -lt $(($(wc -c <all) / 2)) ] || { failed=$((failed + 1)); echo "FAILED: $1 has too much of the library"; }; }
smaller one
finds() {                               # name expected program: compiled in both ways, and by \`tower run'
    echo "$3" >"$1.scm"
    for way in '' --whole; do try 0 '' tower $way "$1.scm" -o "$1"; try 0 "$2" "./$1"; done
    try 0 "$2" tower run "$1.scm"
}
finds local "one" '(define (f names info symbols data rows) (string-append names (car info) "e")) (print (f "o" (list "n") 1 2 3))'
finds quoted 'sort (1 2) #t #f' "(print 'sort \" \" ((symbol-value 'list-tail) '(0 1 2) 1) \" \" (symbol-bound? 'list-index) \" \" (symbol-bound? 'zork))"
smaller quoted
finds assigned '7 8' "(define x 1) (set! x 2) (set-symbol-value! 'x 7) (set-symbol-value! 'zork 8) (print x \" \" (symbol-value 'zork))"
smaller assigned
finds computed '(1 2) 5 #t #f (#t #t)' '(define mine 5) (define (s . l) (string->symbol (string-append* l)))
    (print ((symbol-value (s "list" "-tail")) (list 0 1 2) 1) " " (symbol-value (s "mi" "ne")) " " (symbol-bound? (s "list-" "index")) " " (symbol-bound? (s "zo" "rk")) " " (map procedure? (map symbol-value (list (s "app" "ly") (s "%start-" "program")))))'
finds value '(1 2)' "(print ((car (map symbol-value '(list-tail))) '(0 1 2) 1))"
finds evaluated '(2 3)' "(print (eval-core '(call (global list-tail) (quote (1 2 3)) (quote 1))))"
finds described 'procedure list-index (ok? l), from lib/' "(describe 'list-index)"
finds traced '(list-tail (0 1 2) 1)' "(trace 'list-tail) ((symbol-value 'list-tail) (list 0 1 2) 1)"
echo '(export find) (define (find s) (symbol-value (string->symbol s)))' >finder.scm
finds module '(1 2)' '(use "finder.scm") (print ((find "list-tail") (list 0 1 2) 1))'
program names7.scm <<'END'
(import (scheme base) (scheme write) (scheme eval))
(display ((eval 'list-tail (environment '(scheme base))) '(0 1 2) 1))
END
tower names7.scm -o names7; try 0 '(1 2)' ./names7
# Another linker, or an older one, drops nothing; the rest is the same.
for flags in -Wl,-z,nostart-stop-gc -Wl,--no-gc-sections -fuse-ld=gold; do
    case $flags in -fuse*) command -v ld.gold >/dev/null || continue ;; esac
    LDFLAGS=$flags tower quoted.scm -o quoted; try 0 'sort (1 2) #t #f' ./quoted
done

# Files that are open when the program ends, in whichever way, are complete.
program ends.scm <<'END'
(define how (string->symbol (car (command-line))))
(define ports (map open-output-file (list "end1" (if (eq? how 'full) "/dev/full" "end2") "end3" "end4")))
(for-each (lambda (p) (write-string "all of it" p)) ports)
(close-port (cadddr ports))
(case how
  ((normally full))
  ((exit) (exit 0))
  ((error) (error "it failed"))
  ((hook) (at-exit (lambda () (write-string "." (car ports)))))
  ((thread) (thread-join (spawn (lambda () (exit 0)))))
  ((stdout) (print "more")))
END
tower ends.scm -o ends || failed=$((failed + 1))
ends() {                                # status how text end1
    rm -f end[1-4]; try "$1" "$3" ./ends "$2"
    [ "$(cat end1),$(cat end3),$(cat end4)" = "$4,all of it,all of it" ] || { failed=$((failed + 1)); echo "FAILED: files at the end, $2"; }
}
ends 0 normally ''          'all of it'
ends 0 exit     ''          'all of it'
ends 0 hook     ''          'all of it.'
ends 0 thread   ''          'all of it'
ends 70 error   'it failed' 'all of it'
if [ -c /dev/full ]; then
    ends 70 full 'cannot write file: "/dev/full" (No space left on device)' 'all of it'
    rm -f end[1-4]; ./ends stdout >/dev/full 2>&1; [ "$(cat end1)" = 'all of it' ] || { failed=$((failed + 1)); echo "FAILED: files after an error of stdout"; }
fi
program ends7.scm <<'END'
(import (scheme base) (scheme file))
(write-string "all of it" (open-output-file "end1"))
(error "it failed")
END
try 70 'it failed' tower run ends7.scm
try 0 'all of it' cat end1
tower ends7.scm -o ends7; rm -f end1; ./ends7 2>/dev/null
try 0 'all of it' cat end1

# The text of a file, when compiled
mkdir -p texts; printf 'a "b"\\\n\377' >texts/some.txt
echo '(define s (include-string "texts/some.txt")) (print (string-length s) (byte-ref s 7)) (write s)' >text.scm
try 0 '8255' tower run text.scm
try 0 '' tower text.scm -o text
rm texts/some.txt
try 0 '"a \"b\"\\\n\xff;"' ./text
try 65 'text.scm:1: cannot open file: "texts/some.txt" (No such file or directory)' tower text.scm -o text

# Where a program is, however it is started
mkdir -p there
echo '(print (program-directory))' >there/where.scm
try 0 "$(realpath there)" tower run there/where.scm
try 0 ""                    tower there/where.scm -o where
try 0 "$(realpath .)"     sh -c 'cd / && "$OLDPWD/where"'

# Names with blanks
mkdir 'a directory'
cp one.scm 'a directory/a program.scm'
try 0 one tower run 'a directory/a program.scm'
try 0 '' tower 'a directory/a program.scm' -o 'a directory/a program'
try 0 one './a directory/a program'

# ---- Warnings and errors say where
program warnings.scm <<'END'
(define (f x) (+ x 1))
(define (g)
  (when #f
    (prnt "never")
    (f 1 2)
    (f
      nosuch))
  (print "fine"))
(g)
END
try 0 'warnings.scm:4: warning: unbound variable: prnt'                  tower run warnings.scm
try 0 'warnings.scm:5: warning: f takes 1 argument, here it gets 2'      tower run warnings.scm
try 0 'warnings.scm:6: warning: unbound variable: nosuch'                tower run warnings.scm
try 0 'warnings.scm:4: warning: unbound variable: prnt'                  tower warnings.scm -c -o warnings.c
program assigns.scm <<'END'
(define (sort l) l)
(set! sort reverse)
(define (g) (set! string-append (lambda l "mine")))
(g)
(print (string-append "a" "b"))
END
try 0 'assigns.scm:3: warning: set! of string-append, a procedure of the library, which may go on calling its own' tower run assigns.scm
try 0 'mine'                                                           tower run assigns.scm
program quiet.scm <<'END'
(define-macro (my-or a b) (let ((t (gensym))) `(let ((,t ,a)) (if ,t ,t ,b))))
(define (list . l) (cons 'mine l))
(define later #f)
(set! later (lambda (x y) (list x y)))
(print (my-or #f (later 1 2)) (command-line) (apply + '(1 2)) (vector-length (make-vector 3 0)))
END
tower run quiet.scm >out 2>&1; echo '(mine 1 2)()33' | cmp -s - out || { failed=$((failed + 1)); echo "FAILED: quiet.scm"; cat out; }
program made.scm <<'END'
(print 1)
(print
  (cond (else)))
END
try 65 'made.scm:3: bad syntax' tower run made.scm
# what a macro of the library does not check fails inside of it
inside() {                              # form, message
    printf '(define g 1)\n(define (f x)\n  (print x)\n  %s)\n' "$1" >inside.scm
    try 65 "error: inside.scm:4: bad $2 in $1" tower run inside.scm; try 65 "error: inside.scm:4: bad $2 in $1" tower inside.scm -o inside
}
inside '(case 1 (1 3))'       'case: map: not a list: 1'
inside '(cond 5)'             'cond: car: not a pair: 5'
inside '(let* ((x 1) . 5) x)' 'let*: cdr: not a pair: 5'
echo '(begin 1 . 2)' >inside.scm
try 65 'error: inside.scm:1: bad begin: append-map: not a list: 2 in (begin 1 . 2)' tower run inside.scm
printf '(define-macro (second x)\n  (cadr x))\n(print\n  (second (1)))\n' >inside.scm
try 65 'error: inside.scm:4: bad second: car: not a pair: () in (second (1))' tower run inside.scm
try 65 '  0 in second (inside.scm:2): x = (1)' tower run inside.scm
printf '(define-macro (second x)\n  (error "usage: (second list), not" x))\n(print\n  (second 1))\n' >inside.scm
try 65 'error: inside.scm:4: usage: (second list), not 1 in (second 1)' tower run inside.scm
try 65 'error: inside.scm:4: usage: (second list), not 1 in (second 1)' tower inside.scm -o inside
mistake() { echo "$1" >twice.scm; try 65 "twice.scm:1: two variables with the name \`x' in" tower run twice.scm; }
mistake '(print (let ((x 1) (y 2) (x 3)) x))'
mistake '(define (f x . x) x)'
mistake '(define (f) (define x 1) (define x 2) x)'
mistake '(print (let loop ((x 1) (x 2)) x))'
echo '(define-record-type point (make-point x) point? (x point-x))' >r7rs.scm
try 65 "r7rs.scm:1: \`define-record-type' is for R7RS programs" tower run r7rs.scm

# ---- Variables that are assigned and captured are shown with their values
program cells.scm <<'END'
(define (counter n) (lambda () (set! n (+ n 1)) n))
(define c (counter 5))
(c)
(describe c)
(define (f total l) (for-each (lambda (x) (set! total (+ total x))) l) total)
(f 40 '(1 1 x))
END
try 70 ' n = 6'      tower run cells.scm
try 70 ' total = 42' tower run cells.scm

# ---- The macros of the library, also where the library is not read again
program macros.scm <<'END'
(define c (new-channel 1))
(define m (new-mutex))
(channel-send! c 1)
(print (parallel 1 2) (touch (future 3)) (with-mutex m 4) (select ((receive x c) x) (else 'none))
       (select ((timeout 0) 'late)))
END
try 0 '(1 2)341late' tower run macros.scm
try 0 '(1 2)341late' tower debug macros.scm

# ---- Output that fails
program much.scm <<'END'
(let loop ((i 0)) (print i) (loop (+ i 1)))
END
[ "$(timeout 60 tower run much.scm | head -n 1)" = 0 ] || { failed=$((failed + 1)); echo "FAILED: closed pipe"; }
if [ -c /dev/full ]; then
    try 70 'cannot write file: "stdout" (No space left on device)' sh -c 'tower run much.scm >/dev/full'
    try 70 'cannot write file: "stdout" (No space left on device)' sh -c 'tower run one.scm >/dev/full'
fi

if [ -c /dev/full ]; then
    # The last two lines: what the thread wrote cannot be flushed at the end.
    { tower run "$here/ports.scm"; echo "status $?"; } 2>&1 | sed -E 's/(lib\/[a-z]*\.scm):[0-9]+/\1:N/' >out
    diff - out <<'END' && number=$((number + 1)) || { failed=$((failed + 1)); echo "FAILED: ports.scm"; }
write-string: bad argument: 5
write-char: bad argument: "a"
write-byte: bad argument: #\a
in a handler: in an argument
x
it failed
and went on
cannot write file: "/dev/full" (No space left on device)
others can use it
error: cannot write file: "/dev/full" (No space left on device)
  0 in exit (lib/output.scm:N): code = (0), _ = #<output-port /dev/full>
status 70
END
fi

# On a terminal, one sees what a program prints when it prints it.
program slowly.scm <<'END'
(display "name? ")
(sleep 1000)
END
if script -qec true /dev/null >/dev/null 2>&1; then
    try 124 'name? ' script -qec "timeout 30 tower run slowly.scm" /dev/null
fi

[ $failed = 0 ] && echo "command line: $number tests passed"
exit $failed
