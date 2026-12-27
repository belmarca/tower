#!/bin/sh
# Control-flow graphs: the text in DOT, the page, `tower cfg' and ,cfg (src/cfg.scm, src/cfg.html).
#
#     run.sh            check
#     run.sh --accept   the current graphs of example.scm become the expected ones
# No browser is started: BROWSER is a program of ours.
cd "$(dirname "$0")/../.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM                  # with the line above: clean up then, too
export TMPDIR="$tmp" BROWSER="$tmp/browser"  # pages without a name go to TMPDIR
here=tests/cfg failed=0
unset TOWER_LANGUAGE
fail() { echo "FAILED: $*"; failed=1; }
tower() { timeout 300 bin/tower "$@" </dev/null; }

# ---- The text: a call with its return point, a loop with a test in it, a closure, case-lambda, an unknown call. In the core language, whose IR is shorter.
for name in count largest counter area each; do tower --core cfg $here/example.scm $name --all -o "$tmp/$name.dot" || fail "$name"; done
(cd "$tmp" && cat count.dot largest.dot counter.dot area.dot each.dot) >"$tmp/example"
if [ "$1" = --accept ]; then cp "$tmp/example" $here/example.expected
elif diff $here/example.expected "$tmp/example"; then echo "example: ok"
else fail "example (run.sh --accept, if the compiler now makes other code)"; fi

# ---- Is all of a large file well-formed, in both languages? And is it the same each time, and the same in the page?
tower --core cfg src/expand.scm --all -o "$tmp/expand.dot" 2>/dev/null || fail expand.dot         # it uses other files: warnings
tower --core cfg src/expand.scm --all -o "$tmp/again.dot" 2>/dev/null
cmp "$tmp/expand.dot" "$tmp/again.dot" || fail "not the same twice"
tower --core cfg src/expand.scm --all -o "$tmp/expand.html" 2>/dev/null || fail expand.html
for name in example names; do for end in dot html; do tower cfg $here/$name.scm --all -o "$tmp/$name-r7rs.$end" || fail "$name.$end"; done; done
$here/check.py "$tmp/expand.dot" "$tmp/expand.html" "$tmp/names-r7rs.dot" "$tmp/names-r7rs.html" "$tmp/example-r7rs.dot" "$tmp/example-r7rs.html" || failed=1
# The program in the page, if there is something to run it: does it read all of it, and place the blocks side by side?
if command -v node >/dev/null; then timeout 120 node $here/page.js "$tmp/expand.html" "$tmp/names-r7rs.html" "$tmp/example-r7rs.html" || fail page.js
else echo "page.js: not run, there is no node"; fi

# ---- The commands
tower cfg $here/example.scm nosuch -o "$tmp/x.dot" 2>"$tmp/out"; [ $? = 64 ] && grep -q 'no procedure nosuch' "$tmp/out" || fail "a procedure that is not there"
tower cfg $here/example.scm -o "$tmp/x.png" 2>"$tmp/out"; [ $? = 64 ] && grep -q 'must end in' "$tmp/out" || fail "a file that is neither"
mkfifo "$tmp/opened"
printf '#!/bin/sh\necho "$1" >"%s/opened"\n' "$tmp" >"$BROWSER"; chmod +x "$BROWSER"
cat >"$tmp/in" <<END
(define (fact n)
  (if (= n 0) 1
      (* n (fact (- n 1)))))
,cfg fact "$tmp/fact.dot"
,cfg fact "$tmp/fact.png"
,cfg nosuch
,cfg fact
END
for language in core r7rs; do
    timeout 300 bin/tower --$language <"$tmp/in" >"$tmp/out" 2>&1 &
    page=$(timeout 300 cat "$tmp/opened"); wait $!
    # The page is still there when the REPL has ended.
    grep -q "wrote $page\$" "$tmp/out" && [ -f "$page" ] && $here/check.py "$tmp/fact.dot" "$page" || { fail ",cfg fact, --$language"; cat "$tmp/out"; }
    grep -q 'must end in' "$tmp/out" && grep -q 'nosuch is not a procedure defined here' "$tmp/out" || { fail "mistakes in ,cfg, --$language"; cat "$tmp/out"; }
    grep -q '; line 3' "$tmp/fact.dot" || fail "lines of calls, --$language"
done
echo ',cfg fact' >>"$tmp/in"
BROWSER= DISPLAY= WAYLAND_DISPLAY= timeout 300 bin/tower <"$tmp/in" 2>&1 | grep -q 'there is no display' || fail "no display"
[ $failed = 0 ] && echo "commands: ok"
exit $failed
