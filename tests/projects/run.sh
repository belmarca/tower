#!/bin/sh
# Projects that use others: which versions, hashes, vendor/, publishing. The repositories are in a directory instead of a server.
T=$(cd "$(dirname "$0")/../.." && pwd)
W=$(mktemp -d) || exit 1
trap 'chmod -R u+w "$W"; rm -rf "$W"' EXIT; trap 'exit 1' HUP INT TERM
cd "$W" || exit 1
export TOWER_PROJECTS="$W/cache" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
PATH=$T/bin:$PATH
# Run a command: does it end with this status, and is this in what it prints?
try() { want=$1 text=$2; shift 2; "$@" >"$W/out" 2>&1 </dev/null; got=$?; [ $got = $want ] && { [ -z "$text" ] || grep -qF -- "$text" "$W/out"; } && return; echo "$*" >>"$W/failed"; echo "FAILED: $*: status $got, expected $want and: $text"; head -8 "$W/out"; }
lib() { # name body version
    printf '(define-library (%s main) (export %s) (import (scheme base)%s) (begin (define (%s) %s)))\n' $1 $1 "$4" $1 "$2" > $1/src/$1/main.sld
    sed -i "s/(version \"[^\"]*\")/(version \"$3\")/" $1/project.scm; (cd $1; git add -A; git commit -qm "$3"); }
for p in base left right app; do tower new $p >/dev/null; git -C $p init -q; rm $p/src/$p/greeting.sld $p/tests/greeting.scm $p/src/main.scm; done
U=file://$W
lib base '"base 1.0.0"' 1.0.0; (cd base; try 0 'git push origin v1.0.0' tower publish; try 64 'there is a version 1.0.0 already' tower publish)
lib base '"base 1.1.0"' 1.1.0; (cd base; tower publish >/dev/null); lib base '"base 1.10.0"' 1.10.0; (cd base; tower publish >/dev/null)
lib base '"base 2.0.0"' 2.0.0; (cd base; tower publish >/dev/null)
(cd left; tower add $U/base@1.0.0 >/dev/null); lib left '(base)' 1.0.0 ' (base main)'; (cd left; tower publish >/dev/null)
(cd right; tower add $U/base@1.1.0 >/dev/null); lib right '(base)' 1.0.0 ' (base main)'; (cd right; tower publish >/dev/null)
cd app; printf '(import (scheme base) (scheme write) (left main) (right main))\n(display (list (left) (right)))\n' > src/main.scm
try 0 'left 1.0.0: (import (left ...))' tower add $U/left
try 0 'right 1.0.0' tower add $U/right
try 0 '(base 1.1.0 base 1.1.0)' tower run
try 0 '' tower build; try 0 'base 1.1.0' build/app
try 0 'base 1.10.0' tower add $U/base@1.10.0
try 0 'base 1.10.0 base 1.10.0' tower run
try 65 'which need not be compatible: base' tower add $U/base
try 64 'cannot get the tag v9.0.0' tower add $U/base@9.0.0
try 64 'not the address of a repository' tower add 'ext::sh -c touch% x'
try 64 'not the address of a repository' tower add --upload-pack=x/y
try 0 'base 1.10.0 base 1.10.0' tower run
try 0 '3 projects' tower vendor
mv ../cache ../elsewhere; try 0 'base 1.10.0 base 1.10.0' tower run
rm -r vendor; try 65 'is not here yet, `tower fetch' tower run
try 0 'left 1.0.0' tower fetch; try 0 'base 1.10.0' tower run
f=../cache/file$W/base@1.10.0/src/base/main.sld; chmod u+w $f; echo >>$f
try 64 'somebody has changed' tower fetch
chmod -R u+w ../cache; rm -rf ../cache; (cd ../base; echo ';' >>src/base/main.sld; git commit -qam x; git tag -f v1.10.0 >/dev/null)
try 64 'the tag has been moved' tower fetch
try 65 'is not what it was, its hash is another one: base' tower run
cp project.scm before
sed 's|(base |(../base |' before >project.scm; try 65 'the name of a project has letters, digits and -: ../base' tower run
sed 's|"1.10.0"|"1.10"|' before >project.scm; try 65 'not a version, like "1.2.0"' tower run
sed 's|"file:|"ext:|' before >project.scm; try 65 'not the address of a repository' tower run
[ ! -f "$W/failed" ] && echo "projects: ok"
