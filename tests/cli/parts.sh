#!/bin/sh
# TOWER_PARTS=directory (see bin/tower), as make uses it: the objects of parts that are kept give the same executable
# as a build from nothing, after an edit, after undoing it, and with other options; and gcc runs only for the parts that differ.
#
#     parts.sh [tree]       ../compiler/fuzz/planted.py gives the tree, with a bug
export TOWER_LANGUAGE=core              # of files without imports
root=$(cd "${1:-$(dirname "$0")/../..}" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
cd "$tmp" || exit 1
failed=0
fail() { failed=$((failed + 1)); echo "FAILED: $1"; }

cat >gcc <<'END'
#!/bin/sh
case "$*" in *-DPART*) echo part >>"$COUNT" ;; esac
exec gcc "$@"
END
chmod +x gcc
export CC="$tmp/gcc" COUNT="$tmp/count" OPT=-O0 JOBS=2
build() { "$root/bin/tower" "$1.c" -o "$2"; }                              # a C file, an executable
again() { : >count; TOWER_PARTS=$tmp/kept build "$1" "$2"; }

cat >old.scm <<'END'
(define (squares l) (map (lambda (x) (* x x)) l))
(print "squares:" (squares (list 1 2 3)))
END
sed 's/^(print/;; Lines move, and so do places in the data.\n(define (cubes l) (map (lambda (x) (* x x x)) l))\n(print (cubes (list 4 5)) "a new string" (quote new-symbol))\n&/' old.scm >new.scm
# Their C files have the same name, as that of one program has: it is in the objects.
mkdir a b c
"$root/bin/tower" --whole -c old.scm -o a/p.c && "$root/bin/tower" --whole -c new.scm -o b/p.c || fail "does not compile"
build a/p old; build b/p new; OPT=-O1 build a/p optimized
[ "$(./new | head -n 1)" = '(64 125)a new stringnew-symbol' ] || fail "the program is wrong"

again a/p out; parts=$(wc -l <count); cmp old out || fail "from nothing"
[ "$parts" = "$(ls kept | wc -l)" ] && [ "$parts" -gt 4 ] || fail "$parts parts, but $(ls kept | wc -l) are kept"
again a/p out; cmp old out || fail "the same again"
[ ! -s count ] || fail "the same again, and gcc runs $(wc -l <count) times"
sed '1s/PARTS=/&1/' a/p.c >c/p.c; again c/p out     # the number of parts is no reason to compile the others again
cmp a/p.c c/p.c >/dev/null && fail "the first line does not say how many parts there are"
[ ! -s count ] || fail "another number of parts, and gcc runs $(wc -l <count) times"
again b/p out; cmp new out || fail "after an edit"
[ "$(wc -l <count)" -le 3 ] || fail "after an edit, $(wc -l <count) of $parts parts are compiled"
[ "$(ls kept | wc -l)" -le $((parts + 1)) ] || fail "old parts are left"
again a/p out; cmp old out || fail "after undoing it"
OPT=-O1 again a/p out; cmp optimized out || fail "with another option"

[ $failed = 0 ] && echo "command line: parts that are kept ok"
exit $failed
