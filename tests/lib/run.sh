#!/bin/sh
# Test the library:
#
#     tests/lib/run.sh [-f] ["command that runs programs"]
#
# The command is given a program and its arguments. By default it is the Gambit
# shim. With -f, do more: long runs, many random cases.

here=$(cd "$(dirname "$0")" && pwd)
full= numbers=1000 fuzz=3000 limit=120
if [ "$1" = -f ]; then full=full numbers=20000 fuzz=100000 limit=1800; shift; fi
runner=${1:-$here/../gambit/run.scm}
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
failed=0

run() {                                 # run test arg...
    test=$1; shift
    printf '%-14s' "$test"
    # $runner is unquoted: it may have arguments of its own
    timeout $limit $runner "$here/$test.scm" "$@" $full >"$tmp/out" 2>&1
    status=$?
    if [ $status = 0 ]; then
        tail -n 1 "$tmp/out"
    else
        failed=$((failed + 1))
        [ $status = 124 ] && echo "TIMEOUT after $limit s" || echo "FAILED, status $status"
        tail -n 40 "$tmp/out" | sed 's/^/    /'
    fi
}

run test-macros
run test-base
run test-hash
run test-errors
run test-io "$tmp"
run test-eval
if command -v python3 >/dev/null; then
    python3 "$here/gen-numbers.py" $numbers >"$tmp/numbers"
    run test-numbers "$tmp/numbers"
else
    run test-numbers
    echo "              (python3 not found: no comparison with its conversions)"
fi

# Ways to end a program: expected status, output, errors.
ending() {
    printf '%-14s' "ending"
    $runner "$here/ending.scm" "$1" >"$tmp/out" 2>"$tmp/err"
    status=$?
    if [ "$status" = "$2" ] && [ "$(cat "$tmp/out")" = "$3" ] && [ "$(cat "$tmp/err")" = "$4" ]; then
        echo "$1: ok"
    else
        failed=$((failed + 1))
        echo "$1: FAILED, status $status, output: $(cat "$tmp/out"), errors: $(cat "$tmp/err")"
    fi
}
ending normally 0 "some output" ""
ending exit 3 "some output" ""
ending error 70 "some output" 'error: it failed: (1 "two")'
ending trap 70 "some output" "error: car: bad argument: 5"
ending twice 70 "some output" "error: "
ending hook 9 "some output" "my hook: it failed:"

run fuzz-reader $fuzz 1
run fuzz-reader $fuzz 2

[ $failed = 0 ] && echo "library: all tests passed" || { echo "library: $failed test programs failed"; exit 1; }
