#!/bin/sh
# Random data for `write' and `display', see writing.py. Called by ../run.sh; other numbers: writing.sh "" seed count
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
OPT=${OPT:--O1} "$here/../../../bin/tower" "$here/writing.scm" -o "$tmp/writing" && python3 "$here/writing.py" "$tmp/writing" ${2:-1} ${3:-2000}
