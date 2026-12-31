# The JavaScript back end: a prototype

    build/tower-compiler prog.scm --library lib/ --js -o prog.js
    node prog.js argument ...

`src/backend-js.scm` writes a script; `tower.js`, without its comment lines, stands at the start of it. The compiler
reads that file from beside its library.

**Hosts.** The same script runs in node, in Deno (`deno run -A prog.js`), and in pages and workers, where it only defines
`tower(options)`, with the interface of `runtime/wasm/tower.js` (see the top of `tower.js`; files are in memory; no
environment). The compiler puts all inside `function $program($given)`, so that each call of `tower` starts anew.
`tests/wasm/browser.py -j chromium prog.js argument ...` runs a program in a page, with `-w` in a worker.

**Control.** A procedure is a JavaScript function without parameters that returns the next one to run. Arguments are
in `a0`..`a7` and then in `X`; the value of a return in `$v`. `$S` is our stack: a call pushes what `src/live.scm`
says it needs, then the function that takes them. So a function is written for each place a call returns to. A join or
loop is a label, unless a `goto` reaches it from another function (one that a call returns to); then it is a function
of its own, and the goto pushes what it needs.

**Errors.** An operation that fails throws; `$run` calls `%trap` on top of the stack as it is.

**Values.** A fixnum has 61 bits: a number up to 2^53 - 1 in size, a BigInt beyond, always the number if it can be.
A flonum is a box, `$F`. A variable that `src/improve.scm` holds as a double always has a raw number: in locals, parameters,
registers and frames; it gets a box where it is used as a word. So the back end reads such variables through `js-atom`
(a word) or `js-raw` (a double), never by their names alone: a raw number that got out as a word would be a fixnum. The
flonum fields of a record are raw too, in an array of their own, `e`. A string of the core language is a `Uint8Array`; a character an object, one
for each code point.

**Low-level procedures** that use only numbers (`lib/elementary.scm`) become plain functions; a word of a fixnum is 8 times
its value, as in C. The descriptions that `procedure-name` and `procedure-parameters` read are on the functions; frames
are not described, so a backtrace shows none.

**Tests.** `tests/lib/run.sh tools/compile-and-run-js`: all pass but `test-files`, which starts other programs.

**Missing** (the program says so when it needs one): starting other programs, directories, signals, threads, exact numbers, R7RS, modules, host code, the REPL and
`eval` of modules, the debugger's view of frames and names, `lib/low.scm` for anything but `string=?`, `string-hash`,
`string-copy!` and `%find-byte`.
