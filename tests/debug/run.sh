#!/bin/sh
# Backtraces, descriptions and the REPL: compare what they print with *.expected.
#
#     run.sh            check
#     run.sh --accept   the current output becomes the expected one
cd "$(dirname "$0")/../.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
failures=0

check() {   # name; compares $tmp/name with the expected output, without line numbers of the library
    sed -i -E 's/(lib\/[a-z0-9\/]*\.scm):[0-9]+/\1:N/g' "$tmp/$1"
    if [ "$accept" ]; then cp "$tmp/$1" "tests/debug/$1.expected"
    elif diff "tests/debug/$1.expected" "$tmp/$1"; then echo "$1: ok"
    else echo "$1: FAILED"; failures=1; fi
}
[ "$1" = --accept ] && accept=1

for name in backtrace names deadlock; do
    bin/tower tests/debug/$name.scm -o "$tmp/program" || exit 1
    timeout 120 "$tmp/program" > "$tmp/$name" 2>&1
    check $name
done
# also when run without making an executable; it is known by a path, here
timeout 120 bin/tower run tests/debug/run.scm one "two words" > "$tmp/run" 2>&1; echo "status $?" >> "$tmp/run"
check run
# ... and in the debugger
for name in debug interrupt; do
    timeout 120 bin/tower debug tests/debug/$name.scm < tests/debug/$name.in > "$tmp/$name" 2>&1; echo "status $?" >> "$tmp/$name"
    check $name
done
# The profiler: names and order of the procedures that take more than a tenth of the time
timeout 120 bin/tower profile tests/debug/profile.scm 2>&1 | awk '/%/ { if ($1 + 0 > 10) print $3; if ($2 + 0 > 99) all = 1 } END { print all }' > "$tmp/profile"
check profile
timeout 120 build/tower-compiler --repl < tests/debug/repl.in > "$tmp/repl" 2>&1
check repl
# Deadlocks, threads that are interrupted, errors one cannot return to
timeout 120 build/tower-compiler --repl < tests/debug/waiting.in > "$tmp/waiting" 2>&1; echo "status $?" >> "$tmp/waiting"
check waiting
timeout 120 bin/tower < tests/debug/native.in 2>&1 | sed 's/ in [0-9]* ms$//' > "$tmp/native"
check native
# without the numbers of variables, which change with the library
timeout 120 bin/tower < tests/debug/compiled.in 2>&1 | sed -E 's/([a-z?])[._][0-9]+/\1/g; s/AT\([0-9]+/AT(/g' > "$tmp/compiled"
check compiled
# R7RS programs; (stack) is a library of the program, found next to it, or where we are.
OPT=-O1 timeout 120 bin/tower debug tests/debug/r7rs-debug.scm < tests/debug/r7rs-debug.in > "$tmp/r7rs-debug" 2>&1; echo "status $?" >> "$tmp/r7rs-debug"
check r7rs-debug
(cd tests/debug && timeout 120 ../../bin/tower --r7rs < r7rs-repl.in; echo "status $?") 2>&1 | sed 's/ in [0-9]* ms$//' > "$tmp/r7rs-repl"
check r7rs-repl
[ $failures = 0 ] && echo "debugging: all tests passed"
exit $failures
