#!/bin/sh
# The forms of :std/js, in node, and the tutorial's web app in a page of chromium. Needs make, GERBIL, a built checkout of Gerbil, and GERBIL_DOC, one of
# gerbil-doc; a browser for the pages: $BROWSER, by default chromium (see ../browser.js). Without one of the two it does nothing.
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd)
[ -n "$GERBIL" ] && [ -d "$GERBIL_DOC" ] || { echo "Web app of Gerbil's tutorial: not tested, set GERBIL and GERBIL_DOC"; exit 0; }
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT; trap 'exit 1' HUP INT TERM
GERBIL=$(cd "$GERBIL" && pwd) sh "$here/build.sh" "$GERBIL_DOC" "$work" > "$work/log" 2>&1 || { grep -v ': warning' "$work/log" | tail -30; exit 1; }
if timeout 60 node "$root/runtime/wasm/tower.js" "$work/forms.wasm" | cmp -s - "$here/forms.out"; then echo "the forms of std/js: ok"
else echo "the forms of std/js: FAILED"; timeout 60 node "$root/runtime/wasm/tower.js" "$work/forms.wasm"; exit 1; fi
if timeout 60 node "$root/runtime/wasm/tower.js" "$work/imports.wasm" | cmp -s - "$here/imports.out"; then echo "js-import and import-js: ok"
else echo "js-import and import-js: FAILED"; timeout 60 node "$root/runtime/wasm/tower.js" "$work/imports.wasm"; exit 1; fi
BROWSER=${BROWSER:-chromium}
if [ "$BROWSER" = webkit ] || [ "$BROWSER" = safari ] || command -v "$BROWSER" > /dev/null; then
    if python3 -I "$here/page.py" "$root/runtime/wasm/tower.js" "$work" "$BROWSER" imports > "$work/page" && cmp -s "$work/page" "$here/imports.out"
    then echo "the same in $BROWSER, where code from strings is forbidden: ok"
    else echo "the same in $BROWSER: FAILED"; cat "$work/page"; exit 1; fi
    python3 -I "$here/page.py" "$root/runtime/wasm/tower.js" "$work" "$BROWSER" > "$work/page" && echo "the web app in $BROWSER: ok" || { echo "the web app in $BROWSER: FAILED"; cat "$work/page"; exit 1; }
fi
