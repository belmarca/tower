#!/bin/sh
# Random texts for `read', see reading.py. Called by ../run.sh; other numbers: reading.sh "" seed count
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
OPT=${OPT:--O1} "$here/../../../bin/tower" "$here/reading.scm" -o "$tmp/reading" && python3 "$here/reading.py" "$tmp/reading" ${2:-1} ${3:-200}
