#!/bin/sh
# Test the compiler: first the programs that were once compiled wrongly, run by
# the seed and compiled, also with the checks of the runtime; then about a hundred
# random programs, and 2000 in R7RS that need no C compiler; the tests that remain in loops; the closures and calls that inlining leaves; the size of the C for long procedures, and of ordinary programs. To look for new bugs: make fuzz.
export TOWER_LANGUAGE=core              # of files without imports
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../..
export JOBS="${JOBS:-3}"
set -e

# A program that is compiled wrongly may do anything. For each: 10 minutes with
# compilation, 2 GB, and 1 MB of output.
if command -v python3 >/dev/null; then limited="$here/fuzz/limited.py 600 2000"
else limited="timeout 600"; fi

$limited "$root/build/seed" "$here/regressions.scm"
$limited "$root/build/seed" "$here/scopes.scm"               # the parts of the expander for R7RS
$limited "$root/tools/compile-and-run" "$here/scopes.scm"
$limited "$root/build/seed" "$here/../lib/test-case-lambda.scm"
$limited "$root/tools/compile-and-run" "$here/regressions.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=131072" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/regressions.scm"
$limited "$root/build/seed" "$here/facts.scm"
$limited "$root/tools/compile-and-run" "$here/facts.scm"
$limited "$root/build/seed" "$here/exits.scm"                 # 1000 turns: its memory grows with their square
$limited "$root/tools/compile-and-run" "$here/exits.scm" 1000000
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/exits.scm" 100000
$limited "$root/tools/compile-and-run" "$here/unwinding.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/unwinding.scm" 20000
$limited "$root/tools/compile-and-run" "$here/places.scm"
TOWER_CHECK_TYPES=1 CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/places.scm"
$limited "$root/tools/compile-and-run" "$here/direct.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/direct.scm" 20000
$limited "$root/tools/compile-and-run" "$here/leaves.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/leaves.scm" 5000
$limited "$root/tools/compile-and-run" "$here/calls.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/calls.scm" 2000
for t in clauses lists; do
    $limited "$root/tools/compile-and-run" "$here/$t.scm" 20000
    for cores in 1 3 16; do
        CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 TOWER_CORES=$cores $limited "$root/tools/compile-and-run" "$here/$t.scm" 2000
    done
done
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/slow-arithmetic.scm"
CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=32768" OPT=-O1 $limited "$root/tools/compile-and-run" "$here/lazy-tests.scm"
$limited "$root/tools/compile-and-run" "$here/lazy-tests.scm"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
"$root/build/seed" "$root/src/main.scm" "$here/macro-names.scm" --library "$root/lib/" -o "$tmp/seed.c"
"$root/build/tower-compiler" "$here/macro-names.scm" --library "$root/lib/" -o "$tmp/compiled.c"
cmp "$tmp/seed.c" "$tmp/compiled.c"
[ "$($limited "$root/tools/compile-and-run" "$here/macro-names.scm")" = "(6 ((1 . 2)) (3 4) #t)" ]
if ! command -v python3 >/dev/null; then echo "python3 not found: no random programs"; exit 0; fi
python3 "$here/records.py"
python3 "$here/checks.py"
python3 "$here/polls.py"
python3 "$here/declare.py"
python3 "$here/inline.py"
"$here/counts.sh"
python3 "$here/fuzz/ranges.py" --count 2
python3 "$here/sizes.py"
python3 "$here/fuzz/test_limits.py"
python3 "$here/fuzz/planted.py" --check      # is the code still there that it replaces?
python3 "$here/fuzz/fuzz.py" --first 0 --count 120 --batch 30 --jobs "$JOBS" --modes gc,eval
python3 "$here/fuzz/fuzz.py" --first 0 --count 2000 --batch 200 --jobs "$JOBS" --modes r7rs-eval
python3 "$here/fuzz/fuzz.py" --control --first 0 --count 1000 --batch 200 --jobs "$JOBS" --modes r7rs-eval
python3 "$here/fuzz/fuzz.py" --control --first 0 --count 100 --batch 50 --jobs "$JOBS" --modes r7rs-separate
TOWER_CHECK_TYPES=1 python3 "$here/fuzz/fuzz.py" --records --first 0 --count 120 --batch 30 --jobs "$JOBS" --modes gc
python3 "$here/fuzz/fuzz.py" --direct --first 0 --count 60 --batch 30 --jobs "$JOBS" --modes gc
python3 "$here/fuzz/unsafe.py" --first 1000 --count 200
