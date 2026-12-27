#!/bin/sh
# The generational collector (docs/GENERATIONS.md): `tower --gc=generational', then the suites of the other collector once more.
#
#     run.sh             what `make check' runs: the suites with threads, small blocks and the checks of the heap, and random programs
#     run.sh -f          all suites, with more random programs
#     run.sh name ...    only these suites, as `run.sh threads r7rs'
#
# They run as they are, in a copy of our tree, build/generational, where all is for this collector: the compilers are those that
# `tower --gc=generational run' uses, and the runtime is compiled for it also by those tests that call gcc themselves.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
cd "$root" || exit 1
environment() {                         # command ...: run it in the copy
    ( cd "$tree" && TOWER_GC=generational TOWER_COMPILER="$tree/build/tower-compiler" "$@" )
}
suite() {
    case $1 in
        own) sh "$here/own.sh" ;;
        compiler-itself)                # compiled for this collector, with the heap checked, it still writes the same
            environment build/tower-compiler src/main.scm --library lib/ -o "$tmp/generational.c" &&
                TOWER_GC=generational build/tower-compiler src/main.scm --library lib/ -o "$tmp/copying.c" && cmp "$tmp/generational.c" "$tmp/copying.c" &&
                environment env CFLAGS="-DCHECK_HEAP -DBLOCK_BYTES=262144" OPT=-O1 bin/tower "$tmp/generational.c" -o "$tmp/checked" &&
                "$tmp/checked" src/main.scm --library lib/ -o "$tmp/again.c" && cmp "$tmp/again.c" build/stage1.c && echo "the compiler itself: ok" ;;
        fuzz)
            environment python3 tests/compiler/fuzz/fuzz.py --first 0 --count 90 --batch 30 --jobs 1 --modes gc,eval &&
                environment env TOWER_CHECK_TYPES=1 python3 tests/compiler/fuzz/fuzz.py --records --first 0 --count 60 --batch 30 --jobs 1 --modes gc &&
                environment python3 tests/compiler/fuzz/fuzz.py --control --first 0 --count 100 --batch 50 --jobs 1 --modes r7rs-separate ;;
        programs)
            bench/run.py --check --timeout 600 -i c-O2,tower-generational && bench/control/run.py --check --system tower,generational &&
                bench/real/run.py --small --system tower,generational ;;
        tutorial) environment tests/tutorial/run.py ;;
        gc-long) environment python3 tests/compiler/fuzz/fuzz.py --records --first 5000 --count 300 --batch 30 --jobs 1 --modes gc ;;
        *) environment "tests/$1/run.sh" ;;
    esac
}
if [ "$1" = --one ]; then               # from below: this suite, in the copy that is there
    if suite "$2" >"$tmp/$2.out" 2>&1; then echo "generational: $2 ok"
    else echo "FAILED: generational, $2"; tail -n 40 "$tmp/$2.out"; exit 1; fi
    exit
fi
suites="own compiler-itself threads host fuzz"
case $1 in
    -f) suites="$suites compiler numbers low modules r7rs lib programs debug cli specialize regexp tutorial examples projects gc-long" ;;
    ?*) suites=$* ;;
esac
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
JOBS=${JOBS:-3} make -s generational || exit 1

# ---- The copy. A suite writes only below build/ and temporary directories, so several can run in it at once.
tree=$root/build/generational
mkdir -p "$tree/build"
for d in bin src lib runtime tests tools bench examples docs seed; do
    rm -rf "${tree:?}/$d"; cp -rp "$d" "$tree/$d" || exit 1
done
cp -p Makefile README.md VERSION "$tree"
find "$tree" -name .tower -prune -exec rm -rf {} +
{ echo '#define GENERATIONAL 1'; cat runtime/c/word.h; } >"$tree/runtime/c/word.h"
touch -r runtime/c/word.h "$tree/runtime/c/word.h"
for f in seed version about stage1.c stage2.c; do cp -p "build/$f" "$tree/build/$f"; done
for f in compiler r7rs; do cp -p "build/tower-$f-generational" "$tree/build/tower-$f"; done
cp -p build/runtime-generational.a "$tree/build/runtime.a"; cp -p build/runtime-generational.a "$tree/build/runtime-generational.a"

# ---- Several at once, each as if it had one processor; what they say comes when they have ended.
export tmp tree
printf '%s\n' $suites | JOBS=1 xargs -P "${SUITES:-3}" -I{} sh "$here/run.sh" --one {} && echo "generational: all tests passed"
