#!/bin/sh
# Partial evaluation (docs/SPECIALIZE.md).
#
#     run.sh            check
#     run.sh --accept   the current output becomes the expected one
#
# cases.scm        each expression with and without it; must agree
# languages.scm    small programs in the languages of examples/languages
# backtrace.scm    an error in an interpreted program, in terms of that program
# errors/*.scm     programs for which the compiler has to give up, or complain
# repl.in          `specialize' with ,compile, and another language in the REPL
# Then random programs, and the programs that examples/languages/bench measures.
cd "$(dirname "$0")/../.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
failures=0
[ "$1" = --accept ] && accept=1

check() {   # name; compares $tmp/name with the expected output
    if [ "$accept" ]; then cp "$tmp/$1" "tests/specialize/expected/$1"
    elif diff "tests/specialize/expected/$1" "$tmp/$1"; then echo "$1: ok"
    else echo "$1: FAILED"; failures=1; fi
}
ok() { if [ $? = 0 ]; then echo "$1: ok"; else echo "$1: FAILED"; failures=1; fi; }

(ulimit -v 4000000; timeout 120 build/seed tests/specialize/cases.scm); ok "cases, by the seed"
timeout 120 bin/tower run tests/specialize/cases.scm; ok "cases, compiled"
for name in languages backtrace; do
    timeout 120 bin/tower run tests/specialize/$name.scm > "$tmp/$name" 2>&1; echo "status $?" >> "$tmp/$name"
    check $name
done
for name in tests/specialize/errors/*.scm; do
    echo "== $(basename "$name")"
    timeout 60 build/tower-compiler "$name" --library lib/ -o "$tmp/error.c" 2>&1; echo "status $?"
done > "$tmp/errors"
check errors
timeout 120 build/tower-compiler --repl < tests/specialize/repl.in 2>&1 | sed 's/ in [0-9]* ms$//' > "$tmp/repl"
check repl
timeout 300 tests/compiler/fuzz/fuzz.py --specialized --modes module --first 0 --count 200 --batch 100 --jobs 2 --build build/fuzz-specialize
ok "random programs"
timeout 300 examples/languages/bench/run.py --check; ok "languages"
[ $failures = 0 ] && echo "partial evaluation: all tests passed"
exit $failures
