#!/bin/sh
# Regular expressions (docs/REGEXP.md).
#
# cases.scm        what the document promises, as a whole program; with a module, dates.scm
# repl.in          in the REPL
# constant.scm     what `specialize' leaves of a constant pattern
# limits.py        a pattern with too many states, and the module again, compiled with -s
# compare.py       random patterns and texts, compared with Python's re, with `tower run'. More: compare.py first count
# Who does not use them pays nothing: the same C as without them.
# bench.py         is not a test, but makes the table in the document
cd "$(dirname "$0")/../.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export OPT=${OPT:--O0} JOBS=${JOBS:-2}
failures=0
ok() { if [ $? = 0 ]; then echo "$1: ok"; else echo "$1: FAILED"; failures=1; fi; }

{ bin/tower tests/regexp/cases.scm -o "$tmp/cases" && timeout 60 "$tmp/cases"; }; ok "cases"
timeout 120 build/tower-compiler --repl < tests/regexp/repl.in 2>&1 | sed 's/^\(> compiled \).*/\1.../' | diff tests/regexp/repl.out -; ok "REPL"
echo '(print "hi")' > "$tmp/without.scm"
(echo '(include-library "regexp")'; cat "$tmp/without.scm") > "$tmp/with.scm"
for name in with without; do       # variables have numbers, which differ
    bin/tower -c "$tmp/$name.scm" -o "$tmp/$name.c"; sed 's/_[0-9][0-9]*//g' "$tmp/$name.c" > "$tmp/$name"
done
cmp "$tmp/with" "$tmp/without"; ok "costs nothing if not used"
bin/tower -c tests/regexp/constant.scm -o "$tmp/constant.c" --explain > "$tmp/constant" 2>&1
grep -q "^specialized in word" "$tmp/constant" && ! grep "really makes\|%re-find\|cons \|vector-\|list-" "$tmp/constant"; ok "a constant is code"
tests/regexp/limits.py "$tmp"; ok "limits"
timeout 300 tests/regexp/compare.py 1 "${COUNT:-25}" "$tmp"; ok "random patterns"
[ $failures = 0 ] && echo "regular expressions: all tests passed"
exit $failures
