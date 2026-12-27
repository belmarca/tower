#!/bin/sh
# Tower compiles Gambit's compiler, 33,000 lines of Scheme that were not written for us, and that compiles 13 of its own modules.
# The C must be what Gambit's gsc writes, byte for byte.
#
#     GAMBIT=directory run.sh                the sources of Gambit; it does nothing without them
#     GAMBIT=directory GSC=path run.sh       compare with this gsc, not with the sums in `expected'
#     GAMBIT=directory GSC=path run.sh --accept
#
# GSC must have been built from these very sources: one that `make' builds in a fresh clone is made from older C files.
[ -f "$GAMBIT/gsc/_ptree1.scm" ] || { echo "Gambit's compiler: not tested, set GAMBIT to the directory of its sources"; exit 0; }
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; trap 'exit 1' HUP INT TERM
failed=0
python3 -I "$here/build.py" "$GAMBIT" "$tmp/gsc.scm" && "$root/bin/tower" --r7rs "$tmp/gsc.scm" -o "$tmp/gsc" 2>"$tmp/log" || { cat "$tmp/log"; exit 1; }
modules="_utils _source _parms _env _ptree1 _ptree2 _gvm _back _front _prims _t-c-1 _t-c-2 _t-c-3"
ours="$tmp/ours/gsc" theirs="$tmp/theirs/gsc"             # the modules include files as ../gsc/x.scm
mkdir -p "$ours" "$theirs"; cp "$GAMBIT"/gsc/*.scm "$ours"; cp "$GAMBIT"/gsc/*.scm "$theirs"
cd "$ours" && printf '%s\n' $modules | xargs -P 4 -I{} sh -c 'timeout 300 "$0" {}.scm {}.c > {}.log 2>&1 || { echo "FAILED: {}"; head -5 {}.log; }' "$tmp/gsc"
if [ "$GSC" ]; then
    cd "$theirs" && printf '%s\n' $modules | xargs -P 4 -I{} "$GSC" -c -o {}.c {}.scm
    for m in $modules; do cmp "$ours/$m.c" "$theirs/$m.c" || failed=1; done
    [ "$1" != --accept ] || [ $failed != 0 ] || { cd "$theirs" && for m in $modules; do sha256sum $m.scm $m.c; done > "$here/expected"; }
else
    cd "$ours"
    if grep '\.scm$' "$here/expected" | sha256sum --quiet -c >/dev/null 2>&1; then grep '\.c$' "$here/expected" | sha256sum --quiet -c || failed=1
    else echo "Gambit's compiler: other sources than those of the sums in tests/gambit-compiler/expected; set GSC to compare"; fi
fi
[ $failed = 0 ] && echo "Gambit's compiler: ok, $(cat "$ours"/*.c | wc -c) bytes of C"
exit $failed
