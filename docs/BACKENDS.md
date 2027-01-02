# Adding a target

C is the target that has everything. A second one, WebAssembly, is being made: see the end. This describes what another
one would need, to keep the design honest: when a change makes a line here false, that is a cost to weigh.

How the back ends should share more than they do, and what JavaScript would need: [UNIVERSAL-BACKEND.md](UNIVERSAL-BACKEND.md), a design of which the first steps are built.

## What is shared

Everything up to the IR ([IR.md](IR.md)) knows nothing about C: `expand`, `optimize`,
`lower`, `improve`, and the checker `ir-check`, which runs on every compilation. So do
the library (`lib/`), the evaluator and the REPL. What comes after that, and is not C either, is in files that both back ends use:
`live.scm` (which variables does each call have to save?), `blocks.scm` (at which place of the frame?), `segments.scm` (how much space does a segment
take, where does a procedure test for it, what does a closure say about its arguments?) `cut.scm` and `settle.scm` (segments, and all that is to be decided about them), and `image.scm` (static data as an array of words; for targets with memory).

## What a target provides

**0. A description of itself**: seven answers in `src/target.scm`.

**1. A code generator**, `src/backend-X.scm`: a procedure `(generate-X program port . linkage)`,
where `program` is what `compile-file` returns. For each procedure it asks for `finished-segments`, and writes what stands there: a dozen
forms, in which nothing about the program is left to find out ([LOWER-IR.md](LOWER-IR.md#settled-nothing-left-to-decide)), and one line for each of the
primitives of `src/prims.scm`. What a primitive tests first is made a form of its own, from `src/checks.scm`; the back end only has to
know how to do each test. `write-for-target` in `src/driver.scm` chooses the generator. For modules
([MODULES.md](MODULES.md)), the last argument says what else there is: none, the program is complete;
a symbol, this is the module of that name; a list, the program needs these modules. In both cases
global variables not defined here are found by name.

**2. A runtime**, `runtime/X/`, with:

| | in C |
|---|---|
| the procedures in the table `runtime-procedures` (`src/prims.scm`): strings, files, `apply`, `call/cc`... | `system.c`, `control.c` |
| for `lib/files.scm`: `%change-files`... `%wait-for-program` | `files.c` |
| the environment, as the file `/proc/self/environ`, and the program itself, `/proc/self/exe`: only Linux has them; `lib/files.scm` and `lib/r7rs/system.scm` read them | Linux |
| the operations on threads: `%suspend`, `%schedule`, `%ready!`, `%yield`, `%sleep-until`, `%cancel-sleep`, `%wait-for-fd`, `%cancel-wait-for-fd` | `scheduler.c`, `poll.c` |
| memory | `heap.c` |
| `%closure-parts` and `%stack-frame`, for debuggers. A minimal version answers "unknown" | `inspect.c` |

The contract for primitives, in particular what each does with wrong arguments (call
`%trap`), is in [LANGUAGE.md](LANGUAGE.md). The tests in `tests/lib` check it, and one table of cases, with the operands where it matters, has what
each primitive gives on every target: [tests/targets](../tests/targets/README.md). A new back end should pass that first.

**3. Low-level procedures** ([LOWLEVEL.md](LOWLEVEL.md)), some thirty operations on words and memory. The C target
needs 150 lines for them. A target without words in memory leaves them out and provides `string=?`, `string-hash`,
`string-copy!` and `%find-byte` itself, as the seed does, in place of `lib/low.scm`; for R7RS programs also `%utf8->chars`
and `%chars->utf8`, in place of `lib/r7rs/utf-8.scm`.

**4. A driver**: `bin/tower` knows how to turn the output into something that runs; `src/run.scm`
does it for modules. The interfaces of modules contain nothing about the target.

## What to think about first

*Tail calls and continuations.* All calls in the IR are explicit, and `live.scm`
gives the variables to be saved around each. A target with its own stack (JavaScript,
for example) can either use it, and capture continuations by unwinding, or do as the C
target does: keep frames in an array, return to a loop for each call. The first is
fast for calls, the second for `call/cc` and threads. Loops and local join points are
not calls at all in the IR, so the second costs less than it seems.

*Numbers.* Fixnums have 61 bits and overflow is an error; flonums are another type. A
target with only doubles needs another representation for one of the two.
The optimizer computes with constants only when they and the result are small, so it
does not depend on the limits of the system it runs on.

*Threads.* A target without shared memory runs all green threads on one processor. The
library does not know the difference: `%record-cas!` is then an ordinary test and
assignment.

*Host code.* A program can contain code for its host, tagged with the name of the
target. The signature is the same for all; see
[HOST.md](HOST.md#another-target).

## A path that works

This is the order in which the C target was made; each step can be tested alone.

1. Constants, `let`, `if`, arithmetic, `return`; one procedure.
2. Calls, closures, `join` and `loop`. Now `bench/fib.scm` and `ack.scm` run.
3. Data and `%trap`. `tests/lib/run.sh "command"` takes the command that runs a
   program: start with `test-base`.
4. Files and strings: the compiler can compile itself for the new target.
   `make check-gambit` shows how to compare: it must produce the same bytes.
5. `call/cc`, then threads: `tests/threads/stress.scm`.

## WebAssembly

How it works inside, why, and what went wrong on the way: [WASM.md](WASM.md).

    bin/tower --wasm prog.scm -o prog.wasm                               # without -o: prog.wasm here
    node runtime/wasm/tower.js prog.wasm argument ...                    # or deno run -A, gjs, jsc
    bin/tower run --wasm prog.scm argument ...                           # both at once, with node

`--wasm` goes with the options for the language (`--core`, `--r7rs`), `--strict`, `--safe` and `--explain`, and needs neither a C compiler nor node; only running
needs an engine. The library is compiled with each program, as with `--whole`.

The compiler writes the bytes of the module itself: no C compiler, assembler or linker takes part. `src/backend-wasm.scm` makes trees of
WebAssembly from the IR, `src/wasm.scm` turns them into bytes, and `src/wasm-runtime.scm` is the runtime, written as such trees. Values, objects,
frames and continuations are those of the C target, on a stack of our own in memory; segments are functions that call each other with
`return_call`. A recursive procedure also has a *direct function* (`src/direct-wasm.scm`, [WASM.md](WASM.md#direct-functions)), which uses ordinary calls, to a limited depth. So the engine must have tail calls, functions with two results and bulk memory operations. What a program wants from the system are functions of WASI, preview 1;
`runtime/wasm/tower.js` provides the few that we use, in any JavaScript engine.

*Memory.* The collector copies (`lib/collector.scm`, a low-level procedure; the rest is in `wasm-runtime.scm`). There are two spaces of the same
size, which grow to twice that or more when three eighths are alive; at most 4 GB in all. It runs only where a test for space has failed at the start of a
function, whose arguments are then in a frame: so no value is in a variable of WebAssembly, where nobody could find it.

*Threads* run on one processor, by the same `lib/threads.scm`. There are no signals, so a test for space also serves as a clock: after each quarter of
a megabyte, or 16384 tests, it looks whether the turn is over. Only programs that can start threads pay for this in loops that allocate nothing.

*Files* are those of WASI, with the error numbers of Linux. `tower.js` also provides `/proc/self/environ`, `/proc/self/cmdline` and `/proc/self/exe`.
With gjs, files are read and written as a whole. The shell jsc has no directories, no input, no environment, and its status for any failure is 3.

*In a browser* the same loader defines a function, for a page or a worker; nothing else is needed:

    <script src="tower.js"></script>
    <script>
        tower("prog.wasm", { args: ["argument"], files: { "/data/x.txt": "hello" }, write: (fd, bytes) => show(new TextDecoder().decode(bytes)) })
            .then(({ status, files }) => ...)
    </script>

The files that the program finds and writes are in memory; the comment at the top of `tower.js` has the details. While all threads of the program wait, it has
left (*Waiting in a page*, below), and the page goes on. While it computes, the page stands still: for more than a moment, use a worker. Chromium and Firefox run all of
`tests/wasm/run.sh`, but for one test that wants `/usr`, and the compiler compiles itself there, too:

    tests/wasm/run.sh "tests/wasm/browser.py chromium" "tests/wasm/browser.py -w firefox"          # -w: in a worker

*Itself.* The compiler can be such a program, and then needs nothing but an engine:

    build/tower-compiler src/main.scm --library lib/ --wasm -o tower.wasm
    node runtime/wasm/tower.js tower.wasm src/main.scm --library lib/ --wasm -o again.wasm       # the same bytes

*For debuggers.* Backtraces and descriptions of procedures are those of the C target. The descriptions stand behind the other data, where the collector
does not look, with a table that has two numbers for each function that calls return to. Programs are not slower for it, but a quarter larger.

*Scheme.* Programs in R7RS compile the same way, and `eval` works.

*Host procedures* can have a body for this target, an expression in the core language: see [HOST.md](HOST.md#another-target).

*JavaScript* is called by `(js "...")` bodies of `define-host`: the compiler writes them into `prog.js`, next to `prog.wasm`. See [HOST-JS.md](HOST-JS.md), also for what is still a design.

*Waiting in a page.* JavaScript does nothing else while a program runs, and a page cannot sleep. So when all threads wait, the program leaves WebAssembly: its
threads are in memory, on no stack of the engine, so it only has to return, and the loader enters again by `_resume` when the time is up. Elsewhere it sleeps in place.

Missing, and said so by the program when it needs it: other programs (WASI has none: "Function not implemented"), signals, C, and modules that are
loaded when a program runs. `tests/wasm/run.sh` compares programs with the C target.
