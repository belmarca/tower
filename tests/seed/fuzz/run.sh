#!/bin/sh
# Run both fuzzers for a short while: tests/seed/fuzz/run.sh [reader-inputs [programs]]
#
# Everything is deterministic; to explore further, run the fuzzers with another
# first number, in build/fuzz/. Needs Gambit for the second one.

here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../..
build=$root/build/fuzz
inputs=${1:-100000}
programs=${2:-300}
flags="-std=gnu11 -Wall -Wextra"
sanitize="-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all"

mkdir -p "$build" && cd "$build" || exit 1
${CC:-gcc} $flags $sanitize -o fuzz-reader "$here/fuzz-reader.c" -lm || exit 1
${CC:-gcc} $flags -O2 -o seed "$root/seed/seed.c" -lm || exit 1
${CC:-gcc} $flags $sanitize -o seed-asan "$root/seed/seed.c" -lm || exit 1

./fuzz-reader "$inputs" 1 "$root"/lib/*.scm "$root"/tests/seed/golden/*.scm || exit 1
if command -v gsi > /dev/null; then
    python3 "$here/fuzz-eval.py" --build "$build" --keep "$build/failures" --count "$programs" || exit 1
else
    echo "fuzz-eval: skipped, no Gambit"
fi
