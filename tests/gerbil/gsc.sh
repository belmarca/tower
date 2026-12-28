#!/bin/sh
# In place of Gambit's compiler, for Gerbil's gxc and tests that load what they have compiled: gsc [-o object] [option ...] file.scm
# An object is the Scheme itself, which gambit-eval.scm evaluates when it is loaded. Without -o it is file.o1, or the first of file.o2, file.o3 ... that is not there.
out=
while [ $# -gt 1 ]; do
    case $1 in
        -o) out=$2; shift ;;
        -e | -prelude | -cc-options | -ld-options) shift ;;
        -c | -obj | -link | -exe) echo "gsc: $1: only objects to load can be made here" >&2; exit 1 ;;
    esac
    shift
done
[ -n "$out" ] || { n=1; while [ -e "${1%.scm}.o$n" ]; do n=$((n + 1)); done; out=${1%.scm}.o$n; }
exec cp "$1" "$out"
