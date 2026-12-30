#!/bin/sh
# build.sh link compiler.wasm: dist/ of the package, from the folder that ../wasm.sh filled and Tower's compiler as WebAssembly
# (bin/tower --wasm --core --strict src/r7rs-main.scm -o compiler.wasm). Nothing is published.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../../.." && pwd); dist=$here/dist
rm -rf "$dist"; mkdir -p "$dist/link" "$dist/work"
cp "$1/link.wasm" "$1/link.cold.wasm" "$dist/link/"
cp "$2" "$dist/compiler.wasm"
cp "$root/runtime/wasm/tower.js" "$dist/tower.js"
cp "$root/runtime/wasm/tower.js" "$dist/link/tower.js"          # a second instance of the loader, for link.wasm
cp "$root/runtime/wasm/compiler.mjs" "$dist/"
cp -r "$root/lib" "$dist/lib"
cp "$here"/../../gambit*.s* "$dist/work/"
cp "$here/../../cold-runtime-web.txt" "$dist/cold.txt"
echo '{"type": "commonjs"}' > "$dist/package.json"
