#!/bin/sh
# How much work is equal? on large data? The time of a test says little on a busy machine, so we count instructions: those of a
# program that makes two objects and compares them, less those of one that only makes them. Called by ../run.sh
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
cp "$here/steps.scm" "$tmp" && cd "$tmp" || exit 1  # the counting library goes beside the program
"$here/../../../tools/count-blocks" -o steps steps.scm >build 2>&1 || { cat build; exit 1; }
count() {   # -> n, in thousands
    TOWER_CORES=1 timeout 60 ./steps "$@" >out 2>err || { cat out err; exit 1; }
    n=$(($(sed -n 's/^program \([0-9]*\),.*/\1/p' err) / 1000))
}
passed=0 failed=0
# The limits are what it took in December 2026, and a half more. To remember all that was compared took 1300 million for the list;
# to remember some of it, whatever is found, 1970 million for the graph.
while read -r kind size limit; do
    count $kind $size no; made=$n
    count $kind $size yes; n=$((n - made))
    if [ "$(cat out)" = "#t" ] && [ $n -lt $limit ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1)); echo "  FAILED $kind of $size: $(cat out), $n thousand instructions; the limit is $limit"
    fi
done <<END
list 1500000 95000
tree 700 24000
one-part 1000 4000
lists-of-lists 400 420000
graph 100000 390000
circular 100000 245000
END
echo "$passed passed, 0 known deviations, $failed failed"
