# Roadmap

Status: `[ ]` to do, `[~]` in progress, `[x]` done.

## 1. Self-hosting core
- [x] Specifications: VALUES, LANGUAGE, IR, LIBRARY
- [x] C seed interpreter, which runs the compiler from source
- [x] Standard library
- [x] Front end: expand, optimize, lower, improve
- [x] C back end and runtime: allocation, GC, call/cc in constant time, system calls
- [x] Driver, Makefile, bootstrap to a fixed point; the same bytes when hosted by Gambit
- [~] Performance of compiled code (docs/PERFORMANCE.md)

## 2. Threads and multiple cores (docs/RUNTIME.md)
- [x] A region per processor, one test for space, preemption and collection
- [x] Green threads: spawn, yield, join, sleep, mutexes, waiting rooms, channels
- [x] All cores, with work stealing; futures, parallel map; deadlock detection
- [x] Stress tests, tiny heaps, address and thread sanitizers, `bench/threads.scm`
- [x] Parallel GC
- [x] `select` over several channels, with timeouts
- [x] Input and output that suspends the green thread and not the processor (epoll)
- [x] Remove the timers of finished `select`s from the sleepers, rather than let them expire
- [x] All schedules of small programs, checked one by one: `tower explore`, `make check-schedules` (docs/REPLAY.md)
- [ ] The same for the queues of the processors, their sleep, and the order of stores in memory
- [ ] Mutexes that spin a little when their owner is running
- [x] A second `thread-raise!` cannot make a thread skip its clean-up: it is kept until that is done; `with-cleanup`
- [ ] Replay: R7RS programs, executables, results of `define-host` procedures; on several processors (REPLAY.md, section 3)
- [x] What are the named threads doing? Also shown when there is a deadlock
- [x] Interrupt a thread, raise an error in it, end it (`thread-interrupt!`, `thread-raise!`); control-C
      and deadlocks reach the main thread while it waits

## 3. Introspection
- [x] Backtraces with variable values, `describe`, source and position of procedures
- [x] REPL (`bin/tower` alone), nested levels on error, expressions in the context of any
      frame, continue with a replacement value
- [x] Backtraces show interpreted procedures wherever the error is, with all variables; tail calls stay proper
- [x] The same for native programs: `tower debug prog.scm` starts the REPL when it fails
- [x] Interrupt a running program (control-C), look at the variables of the loop it is in, go on
- [x] A sampling profiler, `tower profile prog.scm`, with the same mechanism
- [x] The profiler by line, as stacks for flame graphs, and in the REPL (`,profile`)
- [x] The debugger for R7RS programs
- [ ] Lines in R7RS programs: breakpoints and steps (`,break file:12`, `,next`); the profiler knows the lines of procedures and loops, not of calls
- [x] Trace and advise procedures (`,trace name`, `advise`)
- [x] Breakpoints at procedures and lines, going on step by step (`,break`, `,step`, `,next`)
- [x] Native compilation inside the REPL (`,compile`): shared objects loaded into the running system
- [~] ... done automatically, in the background, for procedures that are used a lot
- [x] `tower run prog.scm`: compile only the program, load it next to the compiled library (0.1 s for a small one)
- [x] Modules: compile files separately, with the same mechanism (docs/MODULES.md); executables with a library compiled once
- [x] Look at what the compiler makes of a procedure, from the REPL: `,ir name`, `,c name`

## 4. Host interface (FFI)
- [x] Call host code, not "C code": a neutral signature plus one body per target (HOST.md), for example
      `(define-host (hypot (x double) (y double)) double (c "hypot"))`; a JS target would add `(js "Math.hypot")`
- [x] Inline host code, host types (opaque handles), structures, callbacks from the host
- [ ] Callbacks from OS threads that a library made; more processors when many block; host code in R7RS programs

## 5. R7RS-small (docs/R7RS.md)
- [x] A front end of its own with hygienic macros and libraries, and all the standard libraries
      but `(scheme complex)`; large integers and ratios
- [x] Compliance test suite, section by section, with known deviations counted
- [x] Threads for R7RS programs: `(tower threads)`
- [x] Fast integers of any size, also for core programs that start with `(exact-numbers)` (NUMBERS.md)
- [x] Flonum arithmetic in line, and in registers where possible
- [x] A REPL, with the commands of the core's: `tower --r7rs`
- [x] Compile the run-time library once, not with each program: `tower -s`; the test suite uses it with `tower run`
- [ ] Compile `define-library` files separately, as modules. Idea: do not write their hygienic macros to the interface,
      but expand an imported library again from its source, which gives exports, macros and what can be inlined; only
      optimizing and generating code happens once. The commands in src/run.scm need the front end as a parameter.
- [ ] `,m` in the R7RS REPL: show which names a macro has introduced; now a new `tmp` and the user's look the same
- [ ] Backtraces of R7RS programs: start at the first frame of the program, as for arithmetic (`%ratio` is ours)

## 6. Quality
- [~] Benchmarks against C (and Gambit), results in `bench/RESULTS.md`
- [~] Fuzzing: reader, compiler against interpreter, modules, GC stress (all done); next: R7RS programs, against Gambit,
      and macros against their expansion by hand
- [x] README, and a tutorial whose examples are run by a test (docs/TUTORIAL.md)
- [x] How to add a back end: BACKENDS.md
- [x] A checker for the IR (src/ir-check.scm), always on

## Experiments to try
- [x] Generational GC: works and is measured, not merged (question 9). Marking old objects in place, against the longest pauses: a plan
      with measurements says no: short pauses make other programs 10 to 15% slower, and the memory cannot be promised
      (branch `generations`, docs/GENERATIONS.md and docs/MARKING.md there)
- [x] `,trace` and `,break` of library procedures see calls from code that `,compile` made; for modules there is a note (question 14)
- [~] After a change in a large module, compile only the part of its C that differs (branch `parts`). Measured with a prototype: one procedure
      of a 308-line module takes gcc 0.8 s instead of 5.2, inserted lines 0.3; programs execute the same instructions if direct functions that
      gcc inlines are repeated in each part; a module compiled for the first time costs 4 to 10% more. Needs: numbers of variables per
      procedure, names instead of offsets for constants, only the declarations that a part uses
- [x] **Separate compilation is the default**, `--whole` for one small executable. `fib` from nothing: 0.58 s of CPU instead of 10.8 (`gsc -exe`: 1.39)
- [~] Smaller executables without `--whole` (1.4 MB; whole 0.44): the linker takes only the procedures of the library that are needed (branch
      `small`; the prototype makes fib as small as `--whole`, 446 KB, for 0.025 s more in the linker)
- [ ] `,trace` in the REPL does not see calls from modules to the library: objects of their own for it, about 15 lines, but a second compilation
- [ ] A changed procedure in a module of 300 lines costs 5.5 s of CPU, a new one as well: compile only that part (branch `parts`)
- [x] A file saved while `tower -s` compiles it is no longer taken for up to date.
- [x] Memory that ends again after an error is an error again, at every limit, and near the end a program gets slower only within bounds.
- [x] Allocate more before the first collections when much is alive (`MINIMUM_BLOCKS`): half of the gain, for one number (branch `nursery`)
- [x] Partial evaluation: compilers from interpreters (docs/SPECIALIZE.md)
- [ ] ... of interpreters in a module compiled separately; in R7RS programs (`(tower specialize)` has the forms, without the effect)
- [~] Threads that move between processes; heap images (branch mobile)
- [x] All schedules of a threaded program, up to a number of switches; replay, and step backwards (docs/REPLAY.md).
      It has found three bugs in `thread-interrupt!` that no stress test showed
- [~] Types of fields and parameters over a whole program (branch field-types: done, to be decided)
- [x] Cheaper calls and returns: direct functions (docs/DIRECT.md): `fib` takes 1.9 times as long as in C instead of 4.4
- [x] Exact and R7RS programs compiled separately are as fast as with `--whole` too (within 0.2%, MODULES.md)
- [ ] Ranges of integers: `i` is small in the whole loop, so nothing overflows and no index is tested twice. C changed by hand gained 40% in
      spectral-norm and 30% in matmul (FLONUM-LOOPS.md); branch `ranges`
- [~] One expansion of arithmetic for files with exact numbers and R7RS programs: spectral-norm in R7RS 1.44 -> 0.41 s (branch `r7rs-direct`)
- [ ] Direct functions that call closures, and those with flonums in C doubles (DIRECT.md, "Open")
- [x] Exact integers without limit in the core language, for files that begin with `(exact-numbers)` (NUMBERS.md)
- [x] A low level in the same syntax: words, addresses, memory layouts (`define-primitive`, docs/LOWLEVEL.md), for
      programs and the library; strings and symbols use it. The collector stays in C

## 7. What a newcomer missed

From writing a tutorial and a real program (examples/site) with nothing but the documentation. Thirteen kinds of
problems were fixed on the way; these remain, the most annoying first.
- [~] **Fast builds**, which the user wants as a goal of its own, without slower programs (branch `fast-cycle`). Nearly all the
      time is gcc's: 2.9 s for `fib`, as the library is compiled with each program. `tower -s` compiles it once, and is then
      faster than Gambit, but programs are 0 to 5% slower. Found: compiled code loses nothing (instructions within 1%, two of 14 programs 1 to 2%),
      the collector does, as it scans the data of the whole library each time. So: remove that, then make it the default. Also: 16 s after
      a comment in a module of 300 lines changed
- [~] Files and the system: directories, times, environment, other programs (lib/files.scm; branch `example`)
- [~] A file that is not closed loses its data; `string-replace`, `let-values`, files as strings (branch `example`)
- [~] Messages name the primitive, not the procedure called; long backtraces; details of the REPL (branch `messages`)
- [ ] `(write-char (string-ref s i))` breaks text beyond ASCII, as strings are bytes: a decision about the language
- [ ] Tables that keep the hash of each key (branch `table-hash`, built, not fully checked): word-count with a million words 0.75 to
      0.65 s, nothing for the compiler, and entries take half as much memory again. Only if large tables of strings matter
- [~] Regular expressions as a library (branch `regexp`), on `specialize`: a pattern that is known when we compile becomes a procedure for it, like the matcher in
      `examples/languages`; other patterns are interpreted by the same code. Then `format` in the same way
- [~] **Defect in main:** a wrong number of arguments for a library procedure, `(string-split "a b")`, ends the compilation with "IR error", unless
      `--whole` is given (branch `lines`)
- [~] `(set! conuter 5)`, defined nowhere, is accepted without a warning, except in R7RS; some errors of modules and `include` have no line
      (branch `seed`)
- [~] Errors at run time in procedures that were inlined say only `0 in %main`; `tower debug` shows the lines (branch `lines`)
- [~] **Defects of names, in main:** a macro of a module can mean a procedure of the user, if that is defined after the macro's use and has
      the name of one that the macro needs; a user's macro called `list` can disturb the compiler; library macros call the user's `error`
- [~] **Defects of compile time:** the library's new procedures for messages (22% for small whole programs, above); a procedure with many `assert`s
      (667 in one body: 22 s)
- [x] Regular expressions in linear time, constant ones compiled to code (`(include-library "regexp")`, REGEXP.md)
- [ ] Regular expressions for R7RS programs; alternatives of words (1.4 times the instructions of glibc)
- [~] The code after each join point is repeated: 500 `cond`s in one body give 127 MB of C. Share it above some size, at no cost at run time
      (branch `lighter`)
- [~] gcc's time for interruptible loops that reach each other: each becomes a C function with all that it reaches
- [ ] `format`; optional and keyword arguments; records as keys of tables

## Questions for you

Nothing waits for these; each says what is the case until you decide.

1. **Types of record fields over the whole program** (branch `field-types`, 199 lines, tested before modules came): nbody takes
   39% less time, ack 18%, the other 14 programs the same. Not merged. I would leave it out unless records with
   floating-point numbers matter to you.
2. **Exact integers without limit** are a choice for each file, `(exact-numbers)`, and always there in R7RS (NUMBERS.md). As
   the default, programs with floating-point numbers would take 2 to 5 times as long, and executables would double. Agreed?
3. **`tower -s` by default?** Decided (13:44): builds must be fast, but not at the price of run-time speed. So it becomes the default
   as soon as it costs nothing: see section 7. **Open: size.** `fib` has 2.0 MB with `-s` and 0.55 MB as a whole program (Gambit: 10),
   since the linker cannot drop unused parts of the library. Now: accepted for the default, whole programs on request, and dividing
   the library's data so that the linker can drop them comes afterwards.
4. **`.tower/` next to the sources**, or one cache for each user? Now: next to the sources, or `TOWER_CACHE`.
5. **Exporting a record**: a short way to export all procedures of a `define-record`? And renaming on import?
   Now: list the names; full names like `shapes#area` always work.
6. **Host calls that block** (reading a disk, waiting in a library): spare processors for them (branch `blocking-pool`)?
   Now: such a call keeps its processor, the others go on.
7. **Host interface:** should `longjmp` over our frames be supported by default or on request; should `host-link` know
   pkg-config; may foreign OS threads call us back; are host values released when the program ends? See HOST.md.
8. **Chibi's test suite for R7RS** as an independent check: it is somebody else's code, and running it here was
   blocked by the permission settings. Our own 1001 checks pass, with one known deviation. Not run.
9. **Generational collector** (branch `generations`, some 160 lines in the runtime): with 300 MB of live data, typical pauses
   go from 200 ms to 2-4 ms, and the compiler compiles itself in 0.66 s instead of 0.78. But the longest pause stays, programs that
   mostly write into vectors take 15% longer or more, and programs of many threads gain nothing. Now: not merged.
10. **The low level** (LOWLEVEL.md): it is a feature for all programs, though a mistake in it can corrupt memory, as only host code could
   before. The seed does not know it, so the compiler cannot use it for itself (some 100 lines of C would change that). The
   collector stays in C. Agreed?
11. **Flonum fields** (docs/FLONUMS.md on branch `raw-fields`): `(define-record body (flonum x y z))` stores these fields as raw doubles;
   storing anything else there is an error. The word is optional, and without it nothing changes. It is built and works: on a busy
   machine nbody went from 7.9 to 3.0 times C with this word as the only difference in the program (`bench/nbody-flonum.scm`), and
   from 6234 to 2344 instructions for a step. One word more for each such record. nbody as it is written gains nothing, as nothing is
   inferred. It is not merged before you decide. Is such an optional word welcome in the language?
12. **Memory of threaded programs on many cores.** Small heaps are collected less often now, which made binary-trees a quarter faster (0.42
    to 0.31 s) and 200000 waiting threads too (10.9 to 7.8 s). The price: with 16 busy cores `threads` takes 268 MB instead of 189, and the waiting
    threads 504 instead of 363. `USUAL_BLOCKS` in heap.c sets this. Acceptable, or should memory count more?
13. **Size of error messages.** `car: not a pair: 5` instead of `car: bad argument: 5`, and frames with names, cost every executable
    about 50 KB (`fib` 506 to 557 KB), also those that never fail. Compiling a small program as a whole takes our compiler about 22% more
    instructions since then (fib 244 to 298 million; its C grew from 611 to 826 KB), mostly from them: being looked at. Right for you, or an option that leaves the texts out?
14. **Tracing library procedures in modules.** Compiled modules jump straight to the library, which makes them faster; `,trace string-join`
    in the REPL does not see these calls then, and will say so; `tower debug -t string-join` sees them. The REPL could
    compile modules once more for itself instead (some 15 lines, a second object for each module). Is the note enough?
15. **Time of `make check`.** The checks of thread schedules and of replay take 105 s of CPU together. Keep them there, or fewer cases, with the rest
    in `make explore` (74 minutes, on demand)? Now: they stay.
16. **Characters above ASCII in core strings.** Strings are bytes, so `(string-ref s i)` in "é" is a half of it, and `(write-char (string-ref s i))` writes
    wrong text without an error (R7RS programs are right). Proposal: bytes from 128 become characters of their own kind, as in Emacs, which
    are written as that one byte: copying is right then, and searching for ASCII stays fast; `(char->integer (string-ref s i))` on
    binary data would have to be `byte-ref`. Or leave it as it is, documented? Other ways cost more: an error for such bytes,
    counting code points (slow), no `string-ref` at all.

## Later (the design allows for it, the user asked not to build it yet)
- Other targets: JavaScript, x86-64 with our own assembler. The seam is docs/IR.md.
