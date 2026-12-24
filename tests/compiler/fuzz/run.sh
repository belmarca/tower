#!/bin/sh
# Look for bugs in the compiler: run.sh [first [count]]
#
# Every program is compiled in two ways, see README.md; every eighth also with
# sanitizers and in the REPL. Then R7RS programs, compared with Gambit. Programs that go wrong are reduced, printed, and left in
# build/fuzz-compiler/failure-N.scm.
here=$(cd "$(dirname "$0")" && pwd)
first=${1:-10000} count=${2:-2000}
status=0
"$here/fuzz.py" --first "$first" --count "$count" --modes plain,gc || status=1
"$here/fuzz.py" --first "$first" --count $((count * 10)) --modes eval || status=1
"$here/fuzz.py" --first "$first" --count $((count / 8)) --batch 25 --modes asan || status=1
"$here/fuzz.py" --first "$first" --count $((count / 8)) --batch 25 --modes module,module-gc || status=1
"$here/fuzz.py" --first "$first" --count $((count * 10)) --batch 200 --modes r7rs-eval || status=1
"$here/fuzz.py" --first "$first" --count $((count / 4)) --batch 25 --modes r7rs || status=1
exit $status
