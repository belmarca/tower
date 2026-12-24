#!/bin/sh
# Test the host interface: programs that must work, on 1, 3 and all cores, with
# tiny blocks and the heap checked at each collection, and with sanitizers; then
# programs that must be refused by the compiler, or stopped by the runtime.
#
#     run.sh            check
#     run.sh --accept   what the REPL prints now becomes the expected output
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../..
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
failed=0
fail() { failed=$((failed + 1)); echo "FAILED: $1"; head -20 "$tmp/out"; }

# ---- Programs that work

variant() {                             # name flags
    ${CC:-gcc} -std=gnu23 -w -I"$root/runtime/c" $2 "$tmp/$program.c" "$root"/runtime/c/*.c -o "$tmp/$1" -lpthread -lm
}
export TSAN_OPTIONS="suppressions=$here/../threads/tsan.supp"
export ASAN_OPTIONS=detect_leaks=0      # what is alive at the end is not released
export UBSAN_OPTIONS=halt_on_error=1
for program in types callbacks threads; do
    timeout 120 "$root/bin/tower" -c "$here/$program.scm" -o "$tmp/$program.c" || exit 1
    rm -f "$tmp/plain" "$tmp/checked" "$tmp/addresses" "$tmp/races"
    variant plain "-O2" &
    variant checked "-O1 -DCHECK_HEAP -DBLOCK_BYTES=32768" &
    variant addresses "-O1 -g -fsanitize=address,undefined" &
    variant races "-O1 -g -fsanitize=thread" &
    wait
    for v in plain checked addresses races; do
        for cores in 1 3 ""; do
            TOWER_CORES=$cores timeout 120 "$tmp/$v" >"$tmp/out" 2>&1 </dev/null || fail "$program, $v, cores: ${cores:-all}"
        done
    done
    echo "host: $program done"
done

# The C code in several parts.
JOBS=2 timeout 120 "$root/bin/tower" "$here/parts.scm" -o "$tmp/parts" >"$tmp/out" 2>&1 && "$tmp/parts" >"$tmp/out" 2>&1 || fail "parts"
grep -q 'PARTS=1 ' "$tmp/parts.c" && fail "parts.scm is compiled in one part"

# The examples.
example() { timeout 60 "$root/bin/tower" "$root/examples/$1.scm" -o "$tmp/$1" >"$tmp/out" 2>&1; }
example sort && printf 'pear\nfig\napple\n' | "$tmp/sort" | tr '\n' ' ' >"$tmp/out" && grep -q '^apple fig pear $' "$tmp/out" || fail "sort.scm"
example http || fail "http.scm"
if [ -f /usr/include/zlib.h ]; then
    example gzip && "$tmp/gzip" <"$here/types.scm" | gunzip | cmp - "$here/types.scm" >"$tmp/out" 2>&1 || fail "gzip.scm"
fi
echo "host: examples done"

# In the REPL. Messages of the C compiler (on stderr) and times are not compared.
(cd "$root" && timeout 120 bin/tower <tests/host/repl.in 2>/dev/null) | sed 's/ in [0-9]* ms$//' >"$tmp/out"
if [ "$1" = --accept ]; then cp "$tmp/out" "$here/repl.expected"
else diff "$here/repl.expected" "$tmp/out" >"$tmp/diff" || { cp "$tmp/diff" "$tmp/out"; fail "repl.in"; }; fi
echo "host: REPL done"

# ---- Errors

# The program on the standard input must stop with this status and message.
number=0
stops() {                               # status message
    number=$((number + 1))
    { cat; echo; } > "$tmp/e.scm"
    rm -f "$tmp/e"
    if ! timeout 60 "$root/bin/tower" "$tmp/e.scm" -o "$tmp/e" >"$tmp/out" 2>&1; then fail "error $number does not compile"; return; fi
    timeout 20 "$tmp/e" >"$tmp/out" 2>&1 </dev/null
    status=$?
    [ $status = "$1" ] && grep -qF -- "$2" "$tmp/out" || fail "error $number: status $status, expected $1 and: $2"
}
# The compiler must refuse it, with this message.
refused() {                             # message
    number=$((number + 1))
    cat > "$tmp/e.scm"
    if timeout 60 "$root/bin/tower" "$tmp/e.scm" -o "$tmp/e" >"$tmp/out" 2>&1; then fail "error $number: compiled, expected: $1"
    else grep -qF -- "$1" "$tmp/out" || fail "error $number: expected: $1"; fi
}

. "$here/errors.sh"
echo "host: $number errors done"

[ $failed = 0 ] && echo "host: all tests passed"
exit $((failed > 0))
