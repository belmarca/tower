#!/bin/sh
# Test the web server of bench/http with clients that behave, and with others: on 1, 3 and all processors, and
# with sanitizers. It is the program here that uses sockets and many green threads the most.
export TOWER_LANGUAGE=core
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../..
command -v python3 >/dev/null || { echo "http: skipped, there is no python3"; exit 0; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
failed=0
export TSAN_OPTIONS="suppressions=$here/../threads/tsan.supp"
export ASAN_OPTIONS=detect_leaks=0
export UBSAN_OPTIONS=halt_on_error=1

try() {                                 # server processors
    TOWER_CORES=$2 timeout 120 python3 -IS "$here/clients.py" "$tmp/$1" "$tmp/$1-$2" >"$tmp/$1-$2.out" 2>&1 ||
        { echo "FAILED: http, $1, cores: ${2:-all}"; tail -n 30 "$tmp/$1-$2.out"; echo >>"$tmp/failed"; }
}
sanitized() {                           # name flag; everything, with the library
    if OPT=-O0 CFLAGS=$2 timeout 600 "$root/bin/tower" "$tmp/server.c" -o "$tmp/$1"; then try "$1" 3
    else echo "FAILED: http, $1 cannot be compiled"; echo >>"$tmp/failed"; fi
}
timeout 600 "$root/bin/tower" -c "$root/bench/http/server.scm" -o "$tmp/server.c" || exit 1
timeout 600 "$root/bin/tower" "$root/bench/http/server.scm" -o "$tmp/plain" || exit 1
if [ ! "$QUICK" ]; then              # not in `make check', but in `make check-long'
    sanitized addresses -fsanitize=address &
    sanitized races -fsanitize=thread &
fi
for cores in 1 3 ""; do try plain "$cores"; done
wait
[ ! -f "$tmp/failed" ] || failed=$(wc -l <"$tmp/failed")
echo "http: done, $failed failed"
[ $failed = 0 ]
