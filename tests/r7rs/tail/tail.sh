#!/bin/sh
# Tail calls (R7RS 3.5): three million turns through every tail position, and through direct C functions (docs/DIRECT.md), with a C stack
# of 256 KB and 400 MB of heap. If one of them kept a frame, one or the other would be full. Called by ../run.sh
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
one() {                                 # program name-of-variant OPT option...
    program=$1 out=$tmp/$1-$2 optimize=$3; shift 3
    OPT=$optimize "$here/../../../bin/tower" "$@" "$here/$program.scm" -o "$out" 2>/dev/null &&
    (ulimit -s 256; TOWER_CORES=1 TOWER_MEMORY=400 timeout 180 "$out") >"$out.txt" 2>&1 &&
    cmp "$out.txt" "$here/$program.expected" >&2 && echo ok >"$out.ok"
}
for program in positions direct; do
    one $program O2 -O2 & one $program O0 -O0 & one $program whole -O2 --whole &
done
wait
passed=$(ls "$tmp"/*.ok 2>/dev/null | wc -l)
for f in "$tmp"/*.txt; do [ -f "${f%.txt}.ok" ] || { echo "  FAILED $(basename "$f" .txt)"; tail -n 5 "$f"; }; done
echo "$passed passed, 0 known deviations, $((6 - passed)) failed"
