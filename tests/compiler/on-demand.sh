#!/bin/sh
# src/on-demand.scm: a program becomes the same C, whether the library is expanded at once or on demand.
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); cd "$root" || exit 1
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT; trap 'exit 1' HUP INT TERM
failed=0; export OPT=-O0
same() { cmp "$1" "$2" || { echo "on-demand.sh, $3: FAILED"; failed=1; }; }
for f in tests/compiler/whole/*.scm tests/r7rs/6.2-complex.scm tests/r7rs/tower-eval.scm tests/r7rs/tower-declare.scm bench/fib.scm tests/compiler/places.scm src/main.scm src/r7rs-main.scm; do
    compiler=build/tower-compiler; grep -q "^(import" "$f" && compiler=build/tower-r7rs
    $compiler "$f" --library lib/ -o "$tmp/a.c" 2>"$tmp/a.said"; TOWER_WHOLE_LIBRARY=1 $compiler "$f" --library lib/ -o "$tmp/b.c" 2>"$tmp/b.said"
    same "$tmp/a.c" "$tmp/b.c" "$f"; same "$tmp/a.said" "$tmp/b.said" "messages of $f"
done
mkdir "$tmp/p"; cp tests/compiler/whole/late.scm "$tmp/p"; cd "$tmp/p" || exit 1               # `tower run'
"$root/bin/tower" run late.scm </dev/null; cp .tower/*/late.run.c "$tmp/a.c"; rm -r .tower
TOWER_WHOLE_LIBRARY=1 "$root/bin/tower" run late.scm </dev/null; same "$tmp/a.c" .tower/*/late.run.c "tower run"
[ $failed = 0 ] && echo "the library on demand: ok"
exit $failed
