#!/bin/sh
# Test threads: the same program on 1, 3 and all cores; with tiny blocks, so that
# there are collections all the time, and the heap checked at each; and with
# sanitizers. With -f, repeat each many times.
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../..
rounds=2; [ "$1" = -f ] && rounds=30
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
"$root/bin/tower" -c "$here/stress.scm" -o "$tmp/stress.c" || exit 1

variant() {                             # name flags
    ${CC:-gcc} -std=gnu23 -w -I"$root/runtime/c" $2 "$tmp/stress.c" "$root"/runtime/c/*.c -o "$tmp/$1" -lpthread -lm
}
variant plain -O2 &
variant tiny "-O2 -DBLOCK_BYTES=32768" &
variant checked "-O1 -DCHECK_HEAP -DBLOCK_BYTES=65536" &
variant addresses "-O1 -g -fsanitize=address,undefined" &
variant races "-O1 -g -fsanitize=thread" &
wait

export TSAN_OPTIONS="suppressions=$here/tsan.supp"
failed=0
for v in plain tiny checked addresses races; do
    for cores in 1 3 ""; do
        for i in $(seq $rounds); do
            if ! TOWER_CORES=$cores timeout 120 "$tmp/$v" >"$tmp/out" 2>&1; then
                failed=$((failed + 1))
                echo "FAILED: $v, cores: ${cores:-all}"
                grep -v '^ok' "$tmp/out" | head -20
            fi
            case $v in checked|addresses|races) break ;; esac
        done
    done
    echo "threads: $v done"
done
[ $failed = 0 ] && echo "threads: all tests passed"
exit $((failed > 0))
