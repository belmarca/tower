#!/bin/sh
# Test the larger programs in examples/ (those that use C libraries: tests/host).
#
#     run.sh
#     run.sh --accept   the current output becomes the expected one
export TOWER_LANGUAGE=core              # of files without imports
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
failed=0
check() {                               # check what expected actual
    if diff -r "$2" "$3"; then echo "examples: $1 ok"; else echo "FAILED: $1"; failed=1; fi
}

# A web site from Markdown
printf '{{title}} | {{site}}\n{{menu}}\n{{content}}' >"$tmp/page.html"
"$root/bin/tower" run "$root/examples/site/site.scm" -t 'T & T' -p "$tmp/page.html" "$here/site/input" "$tmp/site" >"$tmp/log" 2>&1
echo "exit status $?" >>"$tmp/log"
mv "$tmp/log" "$tmp/site/log"
if [ "$1" = --accept ]; then rm -rf "$here/site/expected"; cp -r "$tmp/site" "$here/site/expected"; fi
check site "$here/site/expected" "$tmp/site"
# With many threads, and the page that is built in: our own documentation has no bad links.
"$root/bin/tower" run "$root/examples/site/site.scm" "$root/docs" "$tmp/docs" >"$tmp/log" 2>&1 && grep -q ' 0 bad links$' "$tmp/log" &&
    grep -q '<a href="LANGUAGE.html">The core language</a>' "$tmp/docs/TUTORIAL.html" && echo "examples: site of docs ok" ||
    { echo "FAILED: site of docs"; cat "$tmp/log"; failed=1; }

# BLAS and LAPACK, if they are installed
if /sbin/ldconfig -p 2>/dev/null | grep -q 'liblapack\.so\.3 '; then
    "$root/bin/tower" run "$root/examples/blas/main.scm" >"$tmp/log" 2>&1
    [ "$(head -3 "$tmp/log" | tr '\n' ' ')" = "32.0 #f64(4.0 5.0 10.0 11.0) #f64(0.8 1.4) " ] && grep -q 'largest error: [0-9.]*e-1[0-9]$' "$tmp/log" && echo "examples: blas ok" ||
        { echo "FAILED: blas"; cat "$tmp/log"; failed=1; }
fi

[ $failed = 0 ] && echo "examples: all tests passed"
exit $failed
