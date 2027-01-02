#!/bin/sh
# The back end for WebAssembly: do programs print the same as those made by way of C?
#
#     tests/wasm/run.sh [engine ...]        by default: node. Others: "deno run -A", gjs, "/path/to/jsc", "tests/wasm/browser.py chromium", the same with firefox
#
# With QUICK=yes, for `make check', without the benchmarks and some of R7RS.
# Needs a build (make), and says nothing about what is missing there: docs/BACKENDS.md.
export TOWER_LANGUAGE=core
cd "$(dirname "$0")/../.." || exit 1
if [ $# = 0 ]; then command -v node >/dev/null || { echo "WebAssembly: not tested, there is no node"; exit 0; }; set -- node; fi
loader=${LOADER:-runtime/wasm/tower.js}
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

check() {                               # check program argument engine ...
    program=$1 size=$2 out=$tmp/$(basename "$1" .scm) compiler=tower-compiler options=--core; shift 2
    case $program in
        tests/r7rs/*) compiler=tower-r7rs options=-O0 ;;
        tests/wasm/numbers.scm|tests/wasm/host.scm) compiler=tower-r7rs options="-O0 --whole" ;;       # backtraces show how much
        tests/wasm/backtraces.scm) options="--core --whole" ;;                                      # has been inlined
    esac
    case $compiler in *r7rs) unset TOWER_LANGUAGE ;; esac                       # we are in a process of our own
    case $options in -O0*) options=${options#-O0}; export OPT=-O0 ;; esac
    build/$compiler "$program" --library lib/ --wasm -o "$out.wasm" 2>"$out.log" &&
        bin/tower $options "$program" -o "$out" 2>>"$out.log" || { echo "$program: does not compile"; tail -n 5 "$out.log"; : >"$tmp/failed"; return; }
    timeout 60 "$out" $size >"$out.want" 2>&1; echo "status $?" >>"$out.want"
    for engine; do
        case $engine in *jsc) end=-- ;; *) end= ;; esac
        case $program,$engine in                      # that shell knows no directories, and says itself that there is no such file
            tests/wasm/files.scm,*jsc|tests/wasm/host.scm,*jsc|tests/r7rs/6.11-exceptions.scm,*jsc) continue ;;
            tests/wasm/host.scm,*browser.py*) continue ;;                                    # no /usr there
            tests/wasm/files.scm,*browser.py*)                                               # there, all files are in memory
                mkdir "$tmp/here" 2>/dev/null; : >"$tmp/here/file"
                engine=$(echo "$engine" | sed "s|browser.py|& -f Makefile -f src -f lib -f docs -f bench -f tests/wasm -f $tmp/here|") ;;
        esac
        timeout 60 $engine "$loader" $end "$out.wasm" $size >"$out.got" 2>&1; echo "status $?" >>"$out.got"
        case $engine in *jsc) sed -i '/^Exception: Error: the program ends with status /{s/.*status /status /;q}' "$out.got" ;; esac       # its own is always 3
        if cmp -s "$out.want" "$out.got"; then echo "$program, $engine: ok"
        else echo "$program, $engine: FAILED"; diff "$out.want" "$out.got" | head -n 10 | cut -c 1-300; : >"$tmp/failed"; fi
    done
}

# Is what comes in what the file says?
same() {
    [ -f "$1" ] || { echo "$1: no expected output"; return 1; }
    cat >"$tmp/said"
    cmp -s "$tmp/said" "$1" || { diff "$1" "$tmp/said" | head -n 10 | cut -c 1-300; return 1; }
}

build/tower-compiler --library lib/ --run tests/wasm/operations.scm || : >"$tmp/failed"

jobs=0
while read -r program size; do
    case $QUICK$program in yesbench/*|yestests/r7rs/[45]*|yestests/r7rs/6.[27]*|yestests/r7rs/tower-tables*) continue ;; esac      # most of the time goes to gcc, for the C to compare with
    check "$program" "$size" "$@" </dev/null &
    jobs=$((jobs + 1)); [ $((jobs % ${JOBS:-4})) = 0 ] && wait
done <<END
bench/ack.scm 5
bench/binary-trees.scm 8
bench/bytecode.scm 1000
bench/closures.scm 1000
bench/fannkuch.scm 7
bench/fib.scm 20
bench/list-ops.scm 100
bench/mandelbrot.scm 50
bench/matmul.scm 30
bench/nbody.scm 1000
bench/nqueens.scm 6
bench/quicksort.scm 1000
bench/sha256.scm 1000
bench/sieve.scm 10000
bench/spectral-norm.scm 30
bench/word-count.scm 1000
tests/compiler/calls.scm
tests/compiler/exits.scm
tests/compiler/direct.scm 20000
tests/compiler/doubles.scm 20000
tests/compiler/facts.scm
tests/compiler/macro-names.scm
tests/compiler/places.scm
tests/compiler/scopes.scm
tests/compiler/unwinding.scm
tests/lib/test-base.scm
tests/lib/test-clauses.scm
tests/lib/test-errors.scm
tests/lib/test-eval.scm
tests/lib/test-hash.scm
tests/lib/test-macros.scm
tests/lib/test-numbers.scm
tests/wasm/collector.scm
tests/wasm/deep.scm 1000000
tests/wasm/threads.scm
tests/threads/priorities.scm
tests/wasm/files.scm $tmp
tests/wasm/backtraces.scm
tests/wasm/numbers.scm
tests/wasm/host.scm
tests/r7rs/4.3-macros.scm
tests/r7rs/5-structure.scm
tests/r7rs/6.10-control.scm
tests/r7rs/6.11-exceptions.scm
tests/r7rs/6.2-complex.scm
tests/r7rs/6.2-numbers.scm
tests/r7rs/6.7-strings.scm
tests/r7rs/tower-eval.scm
tests/r7rs/tower-tables.scm
END
wait

# Without memory: 4 GB is all that a program can have here, C has as much as the machine. So its output is in a file.
build/tower-compiler tests/wasm/memory.scm --library lib/ --wasm -o "$tmp/memory.wasm" || : >"$tmp/failed"
for engine; do
    case $engine in *jsc) end=-- ;; *) end= ;; esac
    if timeout 60 $engine "$loader" $end "$tmp/memory.wasm" 2>&1 | same tests/wasm/memory.out; then echo "tests/wasm/memory.scm, $engine: ok"
    else echo "tests/wasm/memory.scm, $engine: FAILED"; : >"$tmp/failed"; fi
done
# Programs with js bodies, which C cannot run: their output is in a file. Node, and node as a page, and the others that import modules.
for test in js js-r7rs js-objects js-promise js-callbacks js-output js-yield js-library; do
    compiler=tower-compiler; case $test in js-r7rs|js-library) compiler=tower-r7rs ;; esac
    build/$compiler tests/wasm/$test.scm --library lib/ --wasm -o "$tmp/$test.wasm" && [ -s "$tmp/$test.js" ] || { echo "tests/wasm/$test.scm: does not compile"; : >"$tmp/failed"; continue; }
    for engine; do
        case $engine in *jsc|*browser.py*) continue ;; esac
        if { timeout 60 $engine "$loader" "$tmp/$test.wasm" 2>&1; echo "status $?"; } | same tests/wasm/$test.out; then echo "tests/wasm/$test.scm, $engine: ok"
        else echo "tests/wasm/$test.scm, $engine: FAILED"; : >"$tmp/failed"; fi
        [ "$engine" = node ] || continue
        if { timeout 60 node tests/wasm/page.js "$loader" "$tmp/$test.wasm" 2>&1; echo "status $?"; } | same tests/wasm/$test.out; then echo "tests/wasm/$test.scm, as in a page: ok"
        else echo "tests/wasm/$test.scm, as in a page: FAILED"; : >"$tmp/failed"; fi
    done
done
# Calls that wait while their functions are collected
for engine; do
    [ "$engine" = node ] || continue
    if build/tower-compiler tests/wasm/js-events.scm --library lib/ --wasm -o "$tmp/events.wasm" && { timeout 60 node --expose-gc "$loader" "$tmp/events.wasm" 2>&1; echo "status $?"; } | same tests/wasm/js-events.out
    then echo "tests/wasm/js-events.scm, node: ok"; else echo "tests/wasm/js-events.scm, node: FAILED"; : >"$tmp/failed"; fi
done
# A program that waits for what cannot come is no good end, also while JavaScript holds one of its procedures
for engine; do
    [ "$engine" = node ] || continue
    build/tower-compiler tests/wasm/js-stuck.scm --library lib/ --wasm -o "$tmp/stuck.wasm" || { echo "tests/wasm/js-stuck.scm: does not compile"; : >"$tmp/failed"; continue; }
    got=$(timeout 60 node "$loader" "$tmp/stuck.wasm" 2>&1; echo "status $?")
    case $got in "waiting"*"which has nothing left to do"*"status 70") echo "tests/wasm/js-stuck.scm, node: ok" ;; *) echo "tests/wasm/js-stuck.scm, node: FAILED"; echo "$got"; : >"$tmp/failed" ;; esac
done
# cond-expand (compilation-target ...): one program, both targets
for engine; do
    [ "$engine" = node ] || continue
    if build/tower-r7rs tests/wasm/cond-expand.scm --library lib/ --wasm -o "$tmp/ce.wasm" && { timeout 60 node "$loader" "$tmp/ce.wasm" 2>&1; echo "status $?"; } | same tests/wasm/cond-expand.out
    then echo "tests/wasm/cond-expand.scm, WebAssembly: ok"; else echo "tests/wasm/cond-expand.scm, WebAssembly: FAILED"; : >"$tmp/failed"; fi
    if bin/tower tests/wasm/cond-expand.scm -o "$tmp/ce" && { "$tmp/ce" 2>&1; echo "status $?"; } | same tests/wasm/cond-expand.c.out
    then echo "tests/wasm/cond-expand.scm, C: ok"; else echo "tests/wasm/cond-expand.scm, C: FAILED"; : >"$tmp/failed"; fi
    printf '(import (scheme base))\n(cond-expand (,#t 1))\n' >"$tmp/pure.scm"
    case $(bin/tower --r7rs "$tmp/pure.scm" -o "$tmp/pure" 2>&1) in *"an extension of Tower"*) echo "cond-expand with a comma, --r7rs: refused: ok" ;; *) echo "cond-expand with a comma, --r7rs: FAILED"; : >"$tmp/failed" ;; esac
done
# Bodies of another program are refused; and a program without them has no .js
for engine; do
    [ "$engine" = node ] && [ -s "$tmp/js.js" ] && [ -s "$tmp/js-r7rs.js" ] || continue
    cp "$tmp/js.js" "$tmp/right.js"; cp "$tmp/js-r7rs.js" "$tmp/js.js"
    got=$(node "$loader" "$tmp/js.wasm" 2>&1; echo "status $?")
    case $got in *"does not belong to this program"*"status 70") echo "js bodies of another program: ok" ;; *) echo "js bodies of another program: FAILED"; echo "$got"; : >"$tmp/failed" ;; esac
    cp "$tmp/right.js" "$tmp/js.js"
    if [ -e "$tmp/threads.wasm" ] && [ ! -e "$tmp/threads.js" ]; then echo "no .js without js bodies: ok"; else echo "no .js without js bodies: FAILED"; : >"$tmp/failed"; fi
done
# Direct functions (docs/DIRECT.md) that stop now and then: every nth test fails that can stop one. Programs of the fuzzer, too, compared with the seed
for n in 1 3 7; do
    for program in direct doubles deep; do
        [ -e "$tmp/$program.want" ] || continue
        case $program in direct) source=tests/compiler/direct.scm size=20000 ;; doubles) source=tests/compiler/doubles.scm size=20000 ;; *) source=tests/wasm/deep.scm size=1000000 ;; esac
        TOWER_STOPS=$n build/tower-compiler $source --library lib/ --wasm -o "$tmp/$program-$n.wasm" || : >"$tmp/failed"
        for engine; do
            case $engine in *jsc) end=-- ;; *) end= ;; esac
            { timeout 60 $engine "$loader" $end "$tmp/$program-$n.wasm" $size 2>&1; echo "status $?"; } | sed '/^Exception: Error: the program ends with status /d' >"$tmp/$program-$n.got"
            if cmp -s "$tmp/$program.want" "$tmp/$program-$n.got"; then echo "$source, every $n. test stops, $engine: ok"
            else echo "$source, every $n. test stops, $engine: FAILED"; diff "$tmp/$program.want" "$tmp/$program-$n.got" | head -n 10 | cut -c 1-300; : >"$tmp/failed"; fi
        done
    done
done
if command -v python3 node >/dev/null; then
    for kind in --direct --records; do
        python3 tests/compiler/fuzz/fuzz.py --build "$tmp/fuzz" $kind --first 0 --count 90 --batch 30 --jobs "${JOBS:-4}" --modes wasm,wasm-stops-1,wasm-stops-3,wasm-stops-7 || : >"$tmp/failed"
    done
fi
# In a page nobody can sleep: the program leaves while its threads wait, and comes back.
for engine; do
    [ "$engine" = node ] || continue
    if [ -e "$tmp/threads.wasm" ] && [ "$(timeout 60 node tests/wasm/page.js "$loader" "$tmp/threads.wasm" 2>&1; echo "status $?")" = "$(cat "$tmp/threads.want")" ]
    then echo "tests/wasm/threads.scm, as in a page: ok"; else echo "tests/wasm/threads.scm, as in a page: FAILED"; : >"$tmp/failed"; fi
done
# bin/tower --wasm, with and without imports and -o, and tower run --wasm: these run in node
for engine; do
    [ "$engine" = node ] || continue
    printf '(import (scheme base) (scheme write) (scheme process-context))\n(write (cdr (command-line))) (newline) (exit 3)\n' >"$tmp/arguments.scm"
    printf '(define (f x) (* x x))\n(display (f 7)) (newline)\n' >"$tmp/square.scm"
    echo '(print (+ 1 2))' >"$tmp/core.scm"
    got=$(here=$PWD && cd "$tmp" && "$here/bin/tower" --wasm arguments.scm && node "$here/$loader" arguments.wasm a 'b c'; echo "status $?"
          "$here/bin/tower" square.scm --wasm -o other.wasm && node "$here/$loader" other.wasm
          "$here/bin/tower" --core --wasm core.scm && node "$here/$loader" core.wasm
          "$here/bin/tower" run --wasm arguments.scm d; echo "status $?"
          "$here/bin/tower" --core run --wasm core.scm)
    want=$(printf '("a" "b c")\nstatus 3\n49\n3\n("d")\nstatus 3\n3')
    if [ "$got" = "$want" ]; then echo "bin/tower --wasm: ok"; else echo "bin/tower --wasm: FAILED"; echo "$got"; : >"$tmp/failed"; fi
done
# The compiler, compiled to WebAssembly, compiles itself: the same bytes?
build/tower-compiler src/main.scm --library lib/ --wasm -o "$tmp/tower.wasm" || : >"$tmp/failed"
for engine; do
    case $engine in *jsc) end=-- ;; *) end= ;; esac
    again=$tmp/again.wasm command=$engine
    case $engine in *browser.py*) again=again.wasm command=$(echo "$engine" | sed "s|browser.py|& -f src -f lib -o $again=$tmp/$again|") ;; esac
    status=0 start=$(date +%s); timeout 120 $command "$loader" $end "$tmp/tower.wasm" src/main.scm --library lib/ --wasm -o "$again" || status=$?
    if [ $status = 0 ] && cmp "$tmp/tower.wasm" "$tmp/again.wasm"
    then echo "the compiler by itself, $engine: ok"; else echo "the compiler by itself, $engine: FAILED, status $status after $(($(date +%s) - start)) s"; : >"$tmp/failed"; fi
    rm -f "$tmp/again.wasm"
done

[ ! -e "$tmp/failed" ]
