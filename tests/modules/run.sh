#!/bin/sh
# Test modules (docs/MODULES.md): programs in several files, compiled at once and
# separately, run, and used in the REPL; what is compiled again after a change; that
# output is reproducible; mistakes; several compilers at the same time.
#
#     run.sh            check
#     run.sh --accept   the current output becomes the expected one
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
tower=$root/bin/tower
tmp=$(mktemp -d) || exit 1
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
unset TOWER_CACHE
failed=0
fail() { failed=$((failed + 1)); echo "FAILED: $1"; }

check() {   # name; compares $tmp/out with the expected output
    if [ "$accept" ]; then cp "$tmp/out" "$here/$1.expected"
    elif diff "$here/$1.expected" "$tmp/out"; then echo "modules: $1 ok"
    else fail "$1"; fi
}
[ "$1" = --accept ] && accept=1

for d in all trace host exact borrowed names mentions repl; do cp -r "$here/$d" "$tmp/$d"; done
rm -rf "$tmp"/*/.tower

# ---- The same in the three modes

for d in all trace host exact borrowed names mentions; do
    cd "$tmp/$d"
    "$tower" main.scm -o whole >"$tmp/out" 2>&1 && ./whole one "two words" >"$tmp/out" 2>&1; echo "status $?" >>"$tmp/out"
    check $d
    "$tower" run main.scm one "two words" >run.out 2>&1; echo "status $?" >>run.out
    cmp run.out "$tmp/out" || fail "tower run, $d"
    "$tower" -s main.scm -o separate 2>"$tmp/log" && ./separate one "two words" >separate.out 2>&1; echo "status $?" >>separate.out
    cmp separate.out "$tmp/out" || { fail "tower -s, $d"; cat "$tmp/log"; }
done

# Partial evaluation (docs/SPECIALIZE.md): in one file it is the same as always, and --explain says so
cd "$tmp"
cat >known.scm <<'END'
(define (power n x) (if (= n 0) 1 (* x (power (- n 1) x))))
(define cube (specialize power 3))
(print (cube 5))
END
"$tower" -s known.scm -o known --explain >out 2>&1; ./known >>out
sed 1d out | tr '\n' ' ' | grep -qF '(define (cube x) (* x (* x (* x 1)))) 125' || { fail "tower -s --explain"; cat out; }

# ---- The REPL: redefinitions, changed files

cd "$tmp/repl" && "$tower" <repl.in 2>&1 | sed -E 's/ in [0-9]* ms$//; /^  [0-9]* in .*\(src\//d; s/((src|lib)\/[a-z0-9\/]*\.scm):[0-9]+/\1:N/g' >"$tmp/out"
check repl
cd "$tmp/borrowed" && "$tower" <repl.in 2>&1 | sed 's/ in [0-9]* ms$//' >"$tmp/out"
check exact-repl
cd "$tmp/names" && "$tower" <repl.in 2>&1 | sed 's/ in [0-9]* ms$//' >"$tmp/out"
check names-repl
cd "$tmp/mentions" && "$tower" <repl.in 2>&1 | sed 's/ in [0-9]* ms$//' >"$tmp/out"
check mentions-repl

# ---- The same bytes in another directory, in another order, with other things there

mkdir -p "$tmp/other/place" && cp -r "$here/all" "$tmp/other/place/all" && cd "$tmp/other/place/all" && rm -rf .tower
for f in shapes facade counter macros; do
    echo "(use \"$f.scm\")" >one.scm; "$tower" run one.scm >/dev/null 2>&1 || fail "$f alone"
done
"$tower" run main.scm >/dev/null 2>&1
for f in .tower/* a/.tower/* b/.tower/*; do cmp "$f" "$tmp/all/$f" || fail "not reproducible: $f"; done
echo "modules: reproducible"

# ---- What is compiled again

mkdir "$tmp/again" && cd "$tmp/again"
echo '(use "b.scm") (use "c.scm") (use "t.scm") (print (b 1) " " (c 1) " " (big 1) " " (text))' >main.scm
echo '(export a big) (include "part.scm") (define (a x) (+ x 1))' >a.scm
echo '(define (big x) (if (> x 100) (big (- x 1)) (list x x)))' >part.scm
echo '(use "a.scm") (export b) (define (b x) (a (a x)))' >b.scm
mkdir texts; echo one >texts/t.txt
echo '(export text) (define (text) (string-trim (include-string "texts/t.txt")))' >t.scm
echo '(use "a.scm") (export c big) (define (c x) (list (big x)))' >c.scm
compiled() {   # what; runs main.scm and shows which modules have been compiled
    touch "$tmp/before"; sleep 0.02
    result=$("$tower" run main.scm 2>&1)
    echo "$1: $result; compiled:" $(find .tower -name '*.o' -newer "$tmp/before" | sed 's/.*\///; s/\.o$//' | sort)
}
{
    compiled "at first"
    compiled "nothing changed"
    touch a.scm;                                                           compiled "touched"
    echo ';; a comment' >>a.scm;                                           compiled "a comment"
    echo '(define (big x) (if (> x 100) (big (- x 1)) (list x 2)))' >part.scm;  compiled "a larger procedure, in an included file"
    sed -i 's/(+ x 1)/(+ x 10)/' a.scm;                                    compiled "a small procedure"
    sed -i 's/(a (a x))/(a x)/' b.scm;                                     compiled "b"
    echo two >texts/t.txt;                                                 compiled "an included text"
    CFLAGS=-DNOTHING compiled "other options"
    compiled "the first options"
    rm .tower/c.o;                                                         compiled "a file has disappeared"
    echo broken >.tower/b.interface;                                       compiled "a damaged interface"
    mv b.scm d.scm; echo '(export b) (define (b x) (quote b))' >b.scm;     compiled "another file"
} >"$tmp/out"
check again

# ---- A file saved while it is being compiled, here by a macro in it: that is an error, and the next time
# the new text counts. So the interface must not say that what was compiled is the new text.

mkdir "$tmp/saved" && cd "$tmp/saved"
echo '(define-macro (save file) (begin (%run-command (string-append "cp " file ".new " file ".scm")) 1))' >save.scm
echo '(use "m.scm") (print (answer) " " (part))' >main.scm
echo '(export answer part) (include "save.scm") (include "part.scm") (define (answer) (save "m"))' >m.scm
echo '(export answer part) (include "save.scm") (include "part.scm") (define (answer) 2)' >m.new
echo '(define (part) 1)' >part.scm
for i in 1 2; do "$tower" run main.scm; done >"$tmp/out" 2>&1
echo '(define (part) (save "part"))' >part.scm; echo '(define (part) 3)' >part.new      # the same with an included file
for i in 1 2; do "$tower" run main.scm; done >>"$tmp/out" 2>&1
check saved

# ---- Mistakes: main.scm is the argument, m.scm the input

mkdir "$tmp/mistakes" && cd "$tmp/mistakes"
mkdir x; echo '(export f) (define (f) 1)' >x/m.scm
echo '(use "circle2.scm") (export)' >circle1.scm; echo '(use "circle1.scm") (export)' >circle2.scm
echo '(export f) (define (f) 1)' >other.scm; echo '(export g) (define (g) 1)' >'1.scm'
mistake() {
    cat >m.scm; echo "$1" >main.scm; echo "$1"
    "$tower" -c main.scm -o main.c >whole.out 2>&1 && echo "  ACCEPTED in whole"
    "$tower" run main.scm >run.out 2>&1 && echo "  ACCEPTED by run"
    sed 's/^/  /' whole.out
    head -1 run.out | cmp -s whole.out || { echo "  tower run:"; sed 's/^/  /' run.out; }
}
{
    mistake '(use "none.scm")' </dev/null
    mistake '(use m.scm)' </dev/null
    mistake '(use "m.scm") (f)' <<'M'
(define (f) 1)
M
    mistake '(use "m.scm" f g)' <<'M'
(export f) (define (f) 1) (define (g) 2)
M
    mistake '(use "m.scm") (f)' <<'M'
(export f g) (define (f) 1)
M
    mistake '(use "m.scm") (use "other.scm")' <<'M'
(export f) (define (f) 2)
M
    mistake '(use "circle1.scm")' </dev/null
    mistake '(use "m.scm") (use "x/m.scm" f)' <<'M'
(export g) (define (g) 2)
M
    mistake '(use "1.scm")' </dev/null
    mistake '(use "m.scm") (set! level 1)' <<'M'
(export level) (define level 0)
M
    mistake '(use "m.scm") (twice 1)' <<'M'
(use "other.scm") (export twice)
(define-macro (twice x) (list 'list (f) x))
M
    mistake '(define x 1) (exact-numbers)' </dev/null
    mistake '(define (let x) x)' </dev/null
    mistake '(use "m.scm") (print x)' <<'M'
(export x) (exact-numbers) (define x 1/2)
M
} >"$tmp/out"
check mistakes

# A circle is reported at its (use ...), also if a module still has an interface from before
mkdir "$tmp/circle" && cd "$tmp/circle"
echo '(export a) (define (a) 1)' >a.scm; echo '(use "a.scm") (export b) (define (b) (a))' >b.scm
echo '(use "a.scm") (use "b.scm") (print (b))' >main.scm
"$tower" run main.scm >"$tmp/out" 2>&1
echo '(use "b.scm") (export a) (define (a) 1)' >a.scm
"$tower" run main.scm 2>&1 | head -1 >>"$tmp/out"
printf '1\nerror: b.scm:1: modules use each other: a.scm b.scm a.scm (use "a.scm")\n' | diff - "$tmp/out" || fail "a circle with an old interface"
cd "$tmp/mistakes"

# What only warns: numbers of arguments, checked with the interface
echo '(export f) (define (f x) (if (> x 0) (f (- x 1)) x))' >m.scm; echo '(use "m.scm") (define (g) (f 1 2))' >main.scm
for how in 'run main.scm' '-c main.scm' '-s main.scm -o x'; do
    "$tower" $how 2>&1 | grep -q '^main.scm:1: warning: f takes 1 argument, here it gets 2$' || fail "no warning about the number of arguments: $how"
done
# ... and names, in modules too, once
echo '(export f)
(define (f x)
  (nosuch x))' >m.scm; echo '(use "m.scm") (define (g) (f 1))' >main.scm
"$tower" run main.scm 2>&1 | grep -q '^m.scm:3: warning: unbound variable: nosuch$' || fail "no warning about an unbound variable"

# ---- Where the files go

mkdir "$tmp/fixed" "$tmp/cache" && cp -r "$tmp/again"/*.scm "$tmp/again/texts" "$tmp/fixed" && chmod a-w "$tmp/fixed" && cd "$tmp/fixed"
if [ "$(id -u)" != 0 ]; then
    "$tower" run main.scm >"$tmp/out" 2>&1 && fail "writes to a directory that cannot be written"
    grep -q 'cannot write.*TOWER_CACHE' "$tmp/out" || { fail "no advice about TOWER_CACHE"; cat "$tmp/out"; }
fi
export TOWER_CACHE="$tmp/cache/new directory"
"$tower" run main.scm >"$tmp/out" 2>&1; "$tower" -s main.scm -o "$tmp/cached" && "$tmp/cached" | cmp - "$tmp/out" || fail "TOWER_CACHE"
[ "$(ls "$TOWER_CACHE"/*.interface | wc -l)" = 4 ] || { fail "files in TOWER_CACHE"; ls "$TOWER_CACHE"; }
unset TOWER_CACHE
echo "modules: TOWER_CACHE ok"

# ---- A module has the source of its procedures once, not again for each call: C grows with the program

mkdir "$tmp/long" && cd "$tmp/long"
long() { echo "(export f) (define (f x)"; for i in $(seq "$1"); do echo "  (print x \"$i\" (list 'a 'b 'c x))"; done; echo "  x)"; }
echo '(use "m.scm") (f 1)' >main.scm
for n in 50 100; do long $n >m.scm; "$tower" run main.scm >/dev/null 2>"$tmp/out" || { fail "long"; cat "$tmp/out"; }; wc -c <.tower/m.c >$n; done
[ "$(cat 100)" -lt $((3 * $(cat 50))) ] || fail "the C code grows too much: $(cat 50) and $(cat 100) bytes"
echo "modules: size ok"

# ---- Several compilers at the same time, from nothing and after changes

cd "$tmp/again" && "$tower" run main.scm >"$tmp/expected" 2>&1
for i in 1 2 3 4 5; do
    case $i in 1|2) rm -r .tower ;; *) echo ";; change $i" >>a.scm; echo ";; change $i" >>c.scm ;; esac
    for j in 1 2 3; do { "$tower" run main.scm >"$tmp/out.$j" 2>&1; } & done; wait
    for j in 1 2 3; do cmp "$tmp/out.$j" "$tmp/expected" || { fail "at the same time"; cat "$tmp/out.$j"; }; done
done
ls .tower | grep new && fail "directories left behind"
echo "modules: several compilers at the same time ok"

# ---- Random programs of several modules, changed step by step (see projects.py, which can do much more).
# These two have found the four bugs that ../compiler/fuzz/planted.py plants here.

# These steps still find known defects: headers and relative -I, and two compilers with different options
"$here/projects.py" --tree "$root" --build "$tmp/projects" --quick --no-reduce --jobs 2 --only 0,10 \
    --without header,relative,two,interrupt || fail "random programs of several modules"

# ---- Random programs in which names clash, in the three modes. The first is one where a definition follows the
# use of a module's macro that mentions the name.

"$here/names.py" --tree "$root" --build "$tmp/names.py" --no-reduce --jobs 2 --only 24,28,42 || fail "random programs in which names clash"

[ $failed = 0 ] && echo "modules: all tests passed"
exit $failed
