#!/bin/sh
# Chibi-Scheme's test suite for R7RS, unchanged, from a directory with its sources: make check-chibi CHIBI=directory
# Nothing of Chibi is in this repository. docs/R7RS.md tells why some tests fail that the report does not require:
# what we get there is in `expected'. Any other failure is an error.
here=$(cd "$(dirname "$0")" && pwd)
[ -r "$1/tests/r7rs-tests.scm" ] || { echo "usage: make check-chibi CHIBI=directory, with tests/r7rs-tests.scm in it" >&2; exit 64; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/chibi" && cp "$here/test.sld" "$tmp/chibi/" && cp "$1/tests/r7rs-tests.scm" "$tmp/" || exit 1
cd "$tmp" && OPT=${OPT:--O0} timeout 600 "$here/../../bin/tower" run r7rs-tests.scm >out 2>messages </dev/null
status=$?
grep '^FAIL \[' out
tail -n 1 out
[ $status = 0 ] && [ "$(grep '^FAIL \[' out | sed 's/.*, got //')" = "$(cat "$here/expected")" ] || {
    tail -n 5 messages; echo "FAILED: not the failures that we expect (tests/chibi/expected), status $status"; exit 1; }
