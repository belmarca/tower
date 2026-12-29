#!/bin/sh
# Are the procedures of gambit-inline.scm, and the texts in prog.js, the same as the JavaScript that they stand for? Needs a build (make) and node.
cd "$(dirname "$0")" || exit 1
root=$(cd ../.. && pwd); tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT; trap 'exit 1' HUP INT TERM
cp gambit*.s* known-texts.scm texts-two.scm "$tmp"
(cd "$tmp" && "$root/build/tower-r7rs" --gambit known-texts.scm --library "$root/lib/" --wasm -o known-texts.wasm) || exit 1
out=$(node "$root/runtime/wasm/tower.js" "$tmp/known-texts.wasm"); status=$?
echo "$out" | tail -n 20
case $out in *"asked 0 different)") [ $status = 0 ] || exit 1 ;; *) exit 1 ;; esac
# The same program twice in one engine, with promises and threads
(cd "$tmp" && "$root/build/tower-r7rs" --gambit texts-two.scm --library "$root/lib/" --wasm -o texts-two.wasm 2>warnings) || { cat "$tmp/warnings"; exit 1; }
if timeout 60 node texts-two.js "$root/runtime/wasm/tower.js" "$tmp/texts-two.wasm" | cmp -s - texts-two.out; then echo "texts in two programs at once: ok"
else echo "texts in two programs at once: FAILED"; timeout 60 node texts-two.js "$root/runtime/wasm/tower.js" "$tmp/texts-two.wasm"; exit 1; fi
