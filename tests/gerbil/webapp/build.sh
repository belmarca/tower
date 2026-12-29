#!/bin/sh
# build.sh gerbil-doc work: the web app of Gerbil's tutorial (gerbil-doc/src/tutorial/webapp), its sources unchanged, compiled by gxc for the target js and by
# Tower for WebAssembly: work/app.wasm and work/app.js. Needs make, GERBIL (a checkout of Gerbil that is built) and work, which this fills.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); doc=$1; mkdir -p "$2"; work=$(cd "$2" && pwd)
: "${GERBIL:?set GERBIL}"
mkdir -p "$work/src" "$work/out" "$work/home" "$work/std/src"
cp "$doc"/src/tutorial/webapp/src/*.ss "$work/src"; cp "$doc"/src/tutorial/webapp/public/tips.json "$work"
export GERBIL_HOME="$GERBIL/build" GERBIL_GSC=true GERBIL_PATH="$work/home"
# std/js and what it needs, for the target js
[ -d "$work/std/src/std" ] || cp -r "$GERBIL/src/std" "$work/std/src"; cp "$here/../std.ss" "$work/std/src/std/tower-std.ss"
export GERBIL_BUILD_PREFIX="$work/std" GERBIL_LOADPATH="$work/std/lib:$work/std/src"
m=js
while [ -n "$m" ]; do
    (cd "$work/std/src/std" && TARGET=js MODULES="$m" "$GERBIL_HOME/bin/gxi" tower-std.ss)
    m=$(python3 -I "$here/../link.py" "$work/std/lib" std/js 2>&1 >/dev/null | sed -n 's|^no module std/\([^ ]*\) in .*|\1|p')
done
# The app, against std/js of the target js: what its macros make is decided when std/js is compiled. So we compile with a Gerbil home that has that one.
# six.infix wants Gambit's expander of SIX, which the compiler does not load by itself.
rm -rf "$work/js-home"; mkdir -p "$work/js-home/lib"
for f in "$GERBIL"/build/lib/*; do [ "${f##*/}" = std ] || ln -s "$f" "$work/js-home/lib/"; done
cp -rs "$GERBIL/build/lib/std" "$work/js-home/lib/std"; rm -f "$work"/js-home/lib/std/js[.~]*; cp "$work"/std/lib/std/js[.~]* "$work/js-home/lib/std/"
gambit=$GERBIL/src/gambit
"$GERBIL/build/bin/gsc" "-:~~lib=$gambit/lib,~~include=$gambit/include,~~bin=$gambit/bin" -dynamic -o "$work/six-expand.o1" "$gambit/lib/_six/six-expand.scm"
cat > "$work/src/compile.ss" <<END
(load "$work/six-expand.o1")
(import :gerbil/compiler)
(for-each (lambda (m) (compile-module m [output-dir: "$work/out" optimize: #t target: 'js keep-scm: #t generate-ssxi: #t invoke-gsc: #f gsc-options: []]))
          '("element.ss" "counter.ss" "todo.ss"))
END
(cd "$work/src" && unset GERBIL_BUILD_PREFIX && GERBIL_HOME="$work/js-home" GERBIL_LOADPATH="$work/out" "$GERBIL/build/bin/gxi" compile.ss)
cd "$work"; cp "$here"/../gambit*.s* .
files=""
for m in gambit util table control system c3 mop mop-system-classes error interface hash thread readtable repl loader init; do files="$files $GERBIL/src/bootstrap/gerbil/runtime/$m~0.scm"; done
files="$files $(python3 -I "$here/../link.py" "$work/std/lib" std/js) $work/out/element~0.scm $work/out/counter~0.scm $work/out/todo~0.scm"
{
    # the modules of the app, after the runtime has started: what main.js does with its imports
    n=$(echo $files | wc -w); i=0
    inside=$(printf '%s\n' $files | sed -n -e 's|\(~0\)\{0,1\}\.scm$||' -e 's|^.*/\(std/.*\)$|"\1"|p' -e 's|^.*/\(gerbil/runtime/[^/]*\)$|"\1"|p' | tr '\n' ' ')
    for f in $files; do
        case $f in "$work"/out/element~0.scm) echo "(gerbil-runtime-init! '($inside\"gerbil/runtime\"))" ;; esac
        echo "(include \"$f\")"
    done
} > app.scm
"$root/build/tower-r7rs" --gambit app.scm --library "$root/lib/" --wasm -o app.wasm 2> warnings || { grep -v ': warning' warnings | head; exit 1; }
ls -l app.wasm app.js
