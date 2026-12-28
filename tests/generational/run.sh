#!/bin/sh
# The generational collector (docs/GENERATIONS.md): `tower --gc=generational', then the suites of the other collector once more, as they are, in
# a copy of our tree where all is for this one (tree.sh). All of it: run.sh; `make check' has only the first two parts, and
# `make check-long' the others; one of them: tests/part generational r7rs
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
tree=$root/build/generational
cd "$root" || exit 1
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
sh "$here/tree.sh" || exit 1
failed=0
inside() {                              # command ...: run it in the copy
    ( cd "$tree" && TOWER_GC=generational TOWER_COMPILER="$tree/build/tower-compiler" "$@" ) || { failed=1; echo "FAILED, with the generational collector: $*"; }
}

#@ own
sh "$here/own.sh" || failed=1

#@ threads
inside env QUICK=yes tests/threads/run.sh

#@ compiler-itself long
# compiled for this collector, with the heap checked, it still writes the same
{ inside build/tower-compiler src/main.scm --library lib/ -o "$tmp/generational.c" &&
    TOWER_GC=generational build/tower-compiler src/main.scm --library lib/ -o "$tmp/copying.c" && cmp "$tmp/generational.c" "$tmp/copying.c" &&
    inside env CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=262144" OPT=-O1 bin/tower "$tmp/generational.c" -o "$tmp/checked" &&
    "$tmp/checked" src/main.scm --library lib/ -o "$tmp/again.c" && cmp "$tmp/again.c" build/stage1.c && echo "the compiler itself: ok"; } || failed=1

#@ fuzz long
inside python3 tests/compiler/fuzz/fuzz.py --first 0 --count 90 --batch 30 --jobs 1 --modes gc,eval
inside env TOWER_CHECK_TYPES=1 python3 tests/compiler/fuzz/fuzz.py --records --first 0 --count 360 --batch 30 --jobs 1 --modes gc
inside python3 tests/compiler/fuzz/fuzz.py --control --first 0 --count 100 --batch 50 --jobs 1 --modes r7rs-separate

#@ programs long
{ bench/run.py --check --timeout 600 -i c-O2,tower-generational && bench/control/run.py --check --system tower,generational &&
    bench/real/run.py --small --system tower,generational; } || failed=1

#@ threads-all long
inside tests/threads/run.sh

#@ compiler long
inside tests/compiler/run.sh

#@ modules long
inside tests/modules/run.sh

#@ r7rs long
inside tests/r7rs/run.sh

#@ others long
for suite in host numbers low lib debug cli specialize regexp examples projects; do inside "tests/$suite/run.sh"; done
inside tests/tutorial/run.py

#@end
exit $failed
