# Work log

Newest entries at the bottom. Times are local (EST).

| tag | meaning |
|-----|---------|
| START / DONE | a task begins / ends |
| WAIT | blocked on something |
| DEAD END | tried, abandoned, and why |
| EXPERIMENT | a measurement or a try-out, with its result |
| DECISION | a design choice worth remembering |

## 2026-12-24

- 02:15 START specification: value layout, language, IR (`docs/VALUES.md`, `LANGUAGE.md`, `IR.md`).
- 02:15 DECISION: one front end, one small IR, several back ends (C, x86-64 ELF, JavaScript). The runtime
  (GC, I/O, printer) is written in the language itself, so a new target needs only a back end.
- 02:15 DECISION: heap and stack grow toward each other. One comparison checks both.
- 02:15 DECISION: everything on the stack is tagged, return addresses too, so the GC needs no stack maps.
- 02:15 DECISION: flonums live in the word (float self-tagging, Melancon/Serrano/Feeley 2025).
- 02:29 DONE specification.
- 02:31 DONE Gambit shim: run our programs on Gambit until our own seed exists; later a second bootstrap route.
- 02:32 START (subagent, branch `seed`) C seed interpreter, `runtime/c/word.h`, reader fuzzer.
- 02:32 START (subagent, branch `lib`) standard library, `lib/`.
- 02:32 START (subagent, branch `bench`) benchmark suite against C.
- 02:33 START (lead) compiler front end: primitive table, expander, optimizer.
- 02:36 DECISION (user): aim for R7RS-small, with compliance tests. Plan: the core language stays small and
  byte-oriented; R7RS is a language layer hosted on top of it, once the core is self-hosting.
- 02:36 Watcher installed: every ~20 minutes when idle, resume from this log and the roadmap.
- 02:42 DONE (draft) `src/prims.scm expand.scm optimize.scm lower.scm improve.scm`: source to improved IR. Not yet run.
- 02:42 DECISION (user): C is the only target for now; green threads and SMP are part of the design from the start.
  Consequences: the runtime core is C (`runtime/c`), written with the same macros as compiler output; allocation regions are
  per processor; the space test compares against a per-processor `reserve`, so it doubles as preemption and stop-the-world.
- 02:42 DECISION: dropped the "low-level dialect" (raw loads and stores in the language) from the first version: fewer moving parts.
- 02:46 DONE (draft) liveness, static data image, C back end, vm.h. START C runtime (GC, continuations, I/O).
- 02:51 DONE (subagent) benchmark suite, 16 programs, merged. Geometric mean vs C -O2: gcc -O0 2.67x, Gambit 3.55x (safe mode, noisy machine).
- 02:51 START (lead) first compilations: fib through the compiler running on Gambit.
- 02:53 MILESTONE first native program: fib compiled by our compiler (running on Gambit) gives the right answer. fib(40) 0.94 s.
- 03:07 EXPERIMENT fib is 7x C. Cause: GCC's preserve_none passes only 6 arguments in registers (Clang: 12), the rest went through the C stack. Trying: processor in thread-local storage, registers sp hp self a1 a2 a3.
- 03:09 DONE (subagent) standard library with tests, merged. It found 6 bugs in the compiler: next on my list.
- 03:10 MILESTONE stage 1: the compiler compiled itself; the native compiler takes 0.02 s for fib. Output differs from the Gambit-hosted one in one place, investigating.
- 03:11 MILESTONE self-hosting: stage1.c (made on Gambit) == stage2.c (made by the native compiler), byte for byte. The compiler compiles itself in 0.2 s. gcc then needs 20 s.
- 03:11 MILESTONE seed route: the C seed interpreter runs the compiler from source and produces the same bytes as the Gambit route, in 1.8 s. Bootstrapping needs only gcc.
- 03:15 MILESTONE 'make' goes from only gcc to a self-hosted compiler in 12 s: seed -> stage1 -> stage2, identical. All suites pass (library 44000 checks compiled, benchmark programs = C, seed, Gambit route).
- 03:15 START (lead) green threads and SMP. START (subagents) R7RS-small layer; performance.
- 03:15 DONE (subagent) seed interpreter merged: 116 tests, 8M reader inputs and 20000 random programs fuzzed. Found that local definitions do not shadow macros: fixing.
- 03:20 MILESTONE green threads on several cores: spawn/join, channels, mutexes, preemption, work stealing, deadlock detection. First program runs. Now stress tests.
- 03:24 RESULT threads on 1 core: spawn+join 75 ns, yield 30 ns, channel round trip 114 ns, mutex 6 ns. On 16: computing scales, but round trips take 3.9 us (kernel wake-ups) and allocation does not scale (sequential collector). Working on both.
- 03:25 RESULT channel round trip on 16 cores 3882 -> 146 ns, spawn+join 2612 -> 119 ns: idle processors search a few microseconds and steal only what has waited. START parallel garbage collection.
- 03:28 IDEA capture the stack in place: write a continuation header below it and go on below, instead of copying. call/cc, thread switches and stack overflow become O(1). (list-ops did 192 collections, 12.5 GB copied, because of deep stacks.)
- 03:31 RESULT stacks captured in place: list-ops 10.9 s -> 0.40 s (C: 0.52), GC copies 588 MB instead of 12.5 GB. Allocation in 16 threads now 3.6x faster than on one. make check passes with thread and address sanitizers. Wrote docs/RUNTIME.md.
- 03:34 START (lead) introspection: backtraces with values, describe, REPL with nested error levels. START (subagent) host interface.
- 03:41 DONE (lead) introspection: backtraces with source positions and variable values from optimized code at no run-time cost; describe; REPL with nested error levels, evaluation inside any frame, ,return. New rule: a program that defines a library name gets its own variable. Tests cached and run in parallel.
- 03:44 DONE README, docs. check-programs 100 s -> 25 s. START (lead) a checker for the IR.
- 03:46 DONE IR checker, always on: no errors in the compiler, benchmarks and tests. Mistakes in user programs now give one line with the position, no compiler backtrace.
- 03:50 DONE merged a first part of perf (matmul 2.5x, nbody 2.5x, mandelbrot 3.6x faster). The IR checker found an undocumented change of the IR's meaning in the merge: now documented and checked.
- 04:01 DONE (lead) select over channels with timeouts; overview of named threads; deadlock reports show who waits where; docs/BACKENDS.md. A timer started before its thread's stack was saved crashed some runs: fixed, and the scheduler now detects threads made ready twice.
- 04:04 DONE merged: correct space tests (6 bugs, now checked mechanically under CHECK_HEAP), loop peeling, specialization on known procedures ((map f l) becomes a plain loop). START (lead) benchmark run.
- 04:07 RESULT interim benchmarks (busy machine): geometric mean 2.41x C -O2. Best: binary-trees 0.57, mandelbrot 0.98, list-ops 1.18. Worst: sha256 6.9, spectral-norm 6.9, nbody 6.5. Next (lead): memory footprint.
- 04:11 DONE (lead) threads waiting for files, pipes, sockets do not occupy a processor (epoll, runtime/c/poll.c).
- 04:12 START (lead) native compilation inside the REPL: load generated C as a shared object into the running system.
- 04:20 DONE (lead) native code in the REPL: ,compile makes a shared object of the definitions typed so far (0.3 s) and links it to the running system's symbols. fib 19x faster than evaluated. Passes with the heap checked at each collection. Also fixed: our test cache ignored compiler flags, so the heap-checked regressions, added to 'make check' at 04:03, ran without the checks until now.
- 04:29 DONE merged the compiler fuzzer ('make fuzz', 200 random programs in 'make check') and the 5 bugs it found.
- 04:35 DONE (lead) the collector keeps the memory it will copy to next time, instead of giving it back and faulting it in again: collection time -30%, system time -65%, same peak.
- 04:41 MEASURED compiling a trivial program: 0.06 s for us, 6 s of CPU for gcc -O2 (busy machine), as each program recompiles the library's C. PLAN after the R7RS merge: 'tower run prog.scm', compiling only the program and loading it into a process that has the library.
- 04:45 DONE (lead) the generated C is indented by its real depth.
- 04:46 START (lead) ',ir name' and ',c name' in the REPL: see what the compiler makes of a procedure; and pretty-print in the library.
- 04:53 DONE (lead) ',ir name', ',c name' and pretty-print; tested by reading back 1000 random data.
- 04:53 START (lead) merging R7RS-small.
- 04:58 DONE merged R7RS-small: 798 compliance checks pass, 2 marked deviations, 0 failures; the same expected values agree with Gambit and Guile in most sections. Costs about 1.3x the core language on fib and list-ops (busy machine). It also brought fixes for a select that left dead offers, and for eq? on copied constants.
- 04:58 QUESTION for the user: running Chibi's R7RS test suite here as an independent check was blocked by the permission settings; it has not been run. To decide in the morning.
- 04:58 START (lead) 'tower run prog.scm': compile only the program, load it into a process that has the library.
- 05:12 DONE (lead) 'tower run prog.scm arg ...': 0.1 s from source to output for a small program. All benchmarks and library tests give the same output that way.
- 05:12 START (lead) merging the host interface and the new optimizations.
- 05:41 DONE merged the host interface, the optimizations of leaf procedures, 'tower run' for R7RS and scripts. Everything passes, but one full check took 5:40 with a load of 30-40.
- 05:41 FOUND the thread sanitizer reported a race in 2 of 12 runs of a host test: not a race, it did not know about the ordering of our plain loads. Told it, in its builds only: 0 of 24.
- 05:41 START (lead) 'tower debug prog.scm': an error starts the REPL inside of the failed computation.
- 05:42 DONE (lead) 'tower debug': works on optimized native code; ',return 41' makes the failed program go on.
- 05:49 DONE (lead) control-C in the REPL and in 'tower debug': the running procedure, even an optimized loop, appears with its variables; ',go' goes on. Running code pays nothing: it is noticed by the existing space test.
- 05:49 FIXED a test of R7RS that used its own caddr before defining it; now that is an error, as it should be.
- 05:50 START (lead) 'tower profile prog.scm': a sampling profiler, using the same mechanism as control-C.
- 05:55 DONE (lead) 'tower profile': samples each ms of processor time at the next space test; fib slows down by at most 5% while profiled. It shows 40% of word-count in equal?, on the string keys of a hash table.
- 05:59 START (lead) looking for a deadlock report that the threads test gave once in the r7rs worktree (tiny blocks, 3 cores, older scheduler) and never again in 1800 runs.
- 06:08 FOUND it is real, and in the current version too: 'tree of futures' fails in 0.2% of runs with tiny blocks when there are 10 times more processes than cores: a join returns too early, or a thread is lost. Reproducible now with a small program.
- 06:15 CAUSE of the lost threads: a processor that was just starting helped the collector, which believed itself alone and copied without atomic operations, so an object could be copied twice. Checked directly: 10 failures in 5852 runs where that happened, 0 in 3579 where it did not. Fixed (a starting processor waits): 0 failures in 13766 runs of the small program. The larger stress runs are still going.
- 06:18 STOP the lost threads are fixed and tested: 0 failures in 3365 runs of the whole stress test and 13766 of the small one; tests/threads/start.scm finds the old bug in 3 of 3 rounds. The sleep check in the stress test also assumed an idle machine; corrected.
- 06:20 FOUND by typing in the REPL: control-C does nothing while all threads wait (sleep 8), and a deadlock ends the REPL with the session. START (lead) thread-interrupt!: run a procedure on top of the stack of another thread; deadlock becomes an error of the main thread, with its backtrace.
- 06:43 MERGE QUEUE http-stress (agent): threads in blocking calls were never preempted, threads woken by poll.c starved beside computing ones, %close could leave a waiter asleep; all fixed with regressions. Experiment blocking-pool finished, stays unmerged: 1000 blocking calls of 50 ms at once take 0.30 s instead of 12.5 s.
- 06:50 MERGE QUEUE r7rs f9b3ea7: (import (tower threads)) for R7RS programs, check exit 0. Flonum arithmetic for R7RS is a working prototype (mandelbrot 1.93 -> 0.09 s).
- 07:01 STOP thread-interrupt! and thread-raise! work: control-C interrupts a program that waits, a deadlock is an error in the main thread that the REPL survives, select removes its timers. The new stress test found four mistakes on the way (two processors on one stack; a value dropped; an interruption before a new thread has its handlers; an unsynchronized write). Now 0 failures in 1220 runs of six builds.
- 07:03 The user asked for more parallel agents. START five new ones, each on its own branch from lead: modules (separate compilation), generations (GC experiment), introspection (trace, breakpoints, line profiler), newcomer (try everything as a first-time user, check the documents, write a tutorial), low-level (a low-level dialect below the core, experiment); and idle-poll (scheduler). With fuzzer, R7RS and field types that makes nine.
- 07:04 A planted compiler bug made programs that print forever, and the fuzzer collected it all: 15 GB. Stopped; it gets limits. START four more ambitious experiments: portable threads and heap images (continuations sent to other processes), deterministic replay and exploration of schedules, partial evaluation (compilers from interpreters), adaptive native recompilation; and exact integers without limit.
- 07:14 DEAD END (small) merged the branch r7rs by name when it had moved on to an unchecked commit: eval failed in 4 checks. Its agent had already fixed that. Rule from now on: merge the commit that was reported, by hash. main stays at 26c4b4d until then.
- 07:19 Planted compiler bugs show what the fuzzer is worth: 7 caught, 4 missed (facts at joins, closures of a letrec that contain each other, assigned local procedures, quotient type); the generator is being extended for these. verification of lead 2bbeb37: all passes except 6 R7RS checks (4 fixed on r7rs, 2 expect the old deadlock report).
- 07:32 A second runaway program of an agent (17 GB), noticed by the memory guard. Agents now have a hard limit: a cgroup by systemd-run --user.
- 07:36 MERGED r7rs ae977c5 (flonum arithmetic, eval under tower run 11.8 -> 0.12 s, interruptions and deadlocks for R7RS). It reports two limits of thread-interrupt!: a mutex handed to a thread that left is lost, and the timer of an ended sleep stays. START (lead) simpler design: withdraw the thread from its queue and wake it with 'again; no parked threads, no stand-ins.
- 08:14 STOP simpler thread-interrupt!: a waiting thread says what it waits for, is taken out of that queue and woken; no parked threads. Both limits are gone (mutex, timer), and a deadlock is explained: 'thread one waits for a mutex held by thread two'. Also fixed: with-mutex, future and select were unknown in the REPL and tower run (macros of lib/threads.scm were not built in); bin/tower failed with a space in its path (found by tools/reproduce); close raced with epoll_ctl. field-types is finished and waits for a decision; its agent now looks at the cost of calls.
- 08:50 MERGED three fixes for thread-interrupt!, two found by the agent that explores schedules (an interruption that came too early went unnoticed; it could overwrite a value received from a channel), one from adaptive (a signal served by another processor was taken for a deadlock). The explorer also found a mutex released twice, in run 23 after 7 ms: the hammer had 238 runs without a failure. Fixed, together with a mutex that an R7RS thread could keep after its end. Agents' processes now have low priority: load was 80 to 180.
- 08:57 DEAD END space-tests: testing for space only on the paths that take some gains 6% on fib in R7RS programs, for 75 lines of analysis. Not merged. Its measurements of code placement (the same code takes 0.45 to 0.54 s, depending on its address) are now in PERFORMANCE.md.
- 09:03 main is now 3b60980 (checked as e5eaabb: everything passes; R7RS 960 + 190). START check-gambit
- 09:05 STOP check-gambit: same bytes. main and its build/ in the main checkout are current. WAITING for: modules (merging lead, then checks), newcomer (tutorial), seed (fuzzer), replay (two known bugs of thread-interrupt!), full run of tools/reproduce.
- 09:05 Reviewed modules (a9a6303): good, waits for its agent's checks. Removed the worktrees and branches of finished work (bench, lib, host, http-stress, perf, r7rs), all in main.
- 09:06 Reviewed idle-poll (041b817: good; three questions to its agent: 'closed taken for a procedure, endless deadlock reports for a busy main thread, latencies) and introspection (4e03beb: excellent). Planned order of merging: modules, introspection, newcomer, seed, then replay and idle-poll, which both change threads.
- 09:22 START checking lead + modules (a9a6303) in advance. introspection conflicts with modules in src/repl.scm and src/run.scm (both changed how names of programs are kept apart from the library's): its agent resolves that, on top of modules.
- 09:36 MERGED modules (a9a6303): files compiled separately, the library once. Checked in advance as 85abd5f: everything passes but two debugger outputs, which are as good as before or better; accepted.
- 09:38 main is 1d0bb98 (with modules). A small program of two files builds in 0.34 s with -s, 11.9 s as a whole (busy machine), once the library is there.
- 09:42 START checking lead + seed (26688b0) + idle-poll (84a9dac) in advance
- 09:54 STOP tools/reproduce (e5eaabb): the same C code from the seed built by gcc 13, 14, 15, 16 with -O0 and -O2, from Gambit, and from itself; the same executables in two directories with other dates, language, time zone and number of cores.
- 09:56 MERGED seed (26688b0: quotient overflow, better fuzzer with planted bugs) and idle-poll (84a9dac: no OS thread for epoll, time limits for waiting, ports never left locked). Checked in advance as 313a21f: everything passes. main follows.
- 11:07 START again after a pause from 10:02 to 11:00. Benchmarks on a quiet machine, main 0dca27a: geometric mean 2.02 times C -O2 (Gambit 3.54); weakest nbody 6.9, fib 5.0, ack 4.3; fastest mandelbrot 1.06. Threads: spawn and join 67 ns, switch 18 ns, mutex 6 ns; 5.9 times as fast with all cores.
- 11:08 START checking lead + introspection (eeadfc3) + modules (b643a21) in advance
- 11:16 MERGED introspection (eeadfc3: complete backtraces of interpreted code, trace, advice, breakpoints at procedures and lines, stepping, profiles by line and for flame graphs) and modules (b643a21: figures: -s costs 2% of speed). Checked in advance, everything passes; tried by hand with modules.
- 11:27 DEAD END (small) checking the thread fixes (616d940): an error while a thread is ending skips the outer clean-ups of dynamic-wind in R7RS threads; back to its author. EXPERIMENT memory-limit: running out of memory as an ordinary error, never more than half of the machine's memory.
- 11:35 DONE modules (459e409, figures). START again generations and low-level. memory-limit (9e01099) is ready for the check. Checking lead + thread fixes (2976af8) + fuzzer (b8dfb8c)
- 11:43 MERGED the last two known bugs of thread-interrupt!/thread-raise! (2976af8: what a thread does to the state of others happens whole; interruptions during blocking host calls are no longer forgotten) and the fuzzer with modules (b8dfb8c). Everything passes. Next check: memory-limit (9e01099) + r7rs-once (5d96287)
- 11:44 START again specialize (partial evaluation). Reviewed r7rs-once: R7RS REPL and debugger in 116 lines
- 11:54 MERGED memory-limit (9e01099: too much memory is an error like others) and r7rs-once (5d96287: REPL and debugger for R7RS; check-r7rs takes 1.5 minutes instead of 6). Everything passes. DEAD END (measured): waking more than 64 threads at once in poll_wake gains nothing; idle-poll saves 14-42% of CPU time for a server
- 11:55 Reviewed newcomer (tutorial whose examples are tested, clear command line, warnings with positions); being checked. START idea: a second round with a real program
- 12:04 MERGED 97fa513: definitions in the REPL could not use string=? and string-hash, since 05:50 or so (the evaluator did not know two new primitives). A test compares both lists now, and the fuzzer also runs programs in the evaluator
- 12:10 Candidate c8c9c18: lead + newcomer (tutorial, tested) + a compiler crash fixed (1b70edd: a continuation without a name called from two places) + R7RS session in the tutorial; being checked, then make check-gambit. numbers: decided that exact integers are a choice per file, (exact-numbers): files without it have the same code as before, but flonum programs with it take 2 to 5 times as long and executables double
- 12:18 MERGED newcomer (docs/TUTORIAL.md, tested; clear command line; warnings with positions; output at once on terminals) and a compiler fix (1b70edd). Everything passes, also the new check-cli and check-tutorial
- 12:56 MERGED direct functions (ee1d800): fib 4.4 -> 1.9 times C, ack 4.6 -> 3.1, nqueens 2.4 -> 1.9; and a memory bug in loops with flonums (6f5c5b1), found by the new generator of the fuzzer (6251c81). Everything passes. DONE small-data (baff08b): C code of modules grew with the square of a procedure's length. Next check: small-data + examples/site
- 13:06 MERGED small-data (C code of modules grows linearly now) and examples/site (a web site from Markdown; the test checks the links of our docs). Everything passes. word-count got 13% slower by direct functions (equal?, hash): cause known, fix being measured. START R7RS programs in the fuzzer, with Gambit as a second opinion
- 13:08 DECIDED generations: not merged (typical pauses 200 -> 2-4 ms with 300 MB of data, but writes up to 14% slower, threads gain nothing, longest pause as before); question 9 for the user. START two follow-ups: a larger first allocation only when much is alive; design of marking old objects in place. Checking: errors and breakpoints in threads (ada629d)
- 13:23 REPORT of the newcomer, both rounds: 13 kinds of problems fixed, 9 open, now in ROADMAP section 7. START three branches for them: example (files, strings, lost output), fast-cycle (edit-run cycle), messages (errors, backtraces, REPL). REVIEWED low-level (define-primitive, a VM from one table): good, to be merged once it includes the new main
- 13:32 MERGED numbers: exact integers and ratios of any size for files that begin with (exact-numbers), 39168 results compared with Python's; direct functions stop where a number leaves the fixnums. Also errors and breakpoints in threads (example, ada629d). Everything passes, R7RS now 1001 checks. START check-gambit
- 13:42 check-gambit passes on edb45e4 (same bytes). REPORT low-level: hash and string=? as fast as in C, its virtual machine 2.35 s against 2.21 in C (the earlier 'faster than C' was wrong and is withdrawn); being merged with exact integers. FOUND by R7RS fuzzing against Gambit: (make-list -1 'x) built an endless list; (number->string x radix) wrong for radix 1 and for flonums. Benchmarks on edb45e4, loaded machine: 2.0 times C; fib 1.9, ack 2.6; matmul, nbody, spectral-norm look worse, being examined. Checking: word-count fix (calls), R7RS fuzzer (seed)
- 13:46 CORRECTION: check-gambit did not pass on edb45e4, I had read the wrong exit status: the shim did not know bignum? and ratio?. Added, running again. DECIDED by the user: build speed is a goal of its own, but not at the price of run time. Measured, loaded machine: fib 9.8 s whole, 1.07 s with -s (library compiled before), Gambit 1.70 s; our own compiler takes 0.12 s of it. fast-cycle: -s without loss of speed, then as the default
- 13:46 check-gambit passes with the shim corrected: the same 9.6 MB of C, compared byte for byte
- 13:58 MERGED the word-count fix (leaves need no direct function: 1.4% fewer instructions than before direct functions, main had 8.3% more) and the R7RS fuzzer (against Gambit and the evaluator). Everything passes; one expectation in the test of the fuzzer's limits was out of date
- 13:59 DEAD END (measured): marking old objects in place. Pauses below 20 ms with 300 MB would need some 375 lines, make list-ops 13% and fannkuch 15% slower than main, and memory could not be promised; docs/MARKING.md on the branch generations keeps the plan. REVIEWED specialize: interpreters disappear when their program is known at compile time (Small: 31 s -> 0.11 s, as fast as by hand); wanted in main, being finished. Checking: low-level (4ac6881)
- 14:12 MERGED low-level (4ac6881): define-primitive, procedures on machine words in the same syntax, and a virtual machine from one table (examples/vm.scm). Everything passes. SETTLED: no regression in matmul, nbody, spectral-norm: the same number of instructions as in 0dca27a; the worse ratios came from the busy machine, so ratios to C are only comparable on a quiet one. REVIEWED nursery (small heaps collected less often), messages
- 14:14 DEAD END (measured by hand-changed C): direct calls of closures gain 4 to 14%, not worth a second version of so many procedures (DIRECT.md). NEW tools/count-instructions, for a busy machine. Checking: nursery + calls + seed (R7RS and exact numbers in the fuzzer, 2000 R7RS programs in make check). START flonums in records: nbody is the largest gap to C
- 14:27 MERGED nursery (small heaps are collected less often: binary-trees 0.42 -> 0.31 s, 200000 waiting threads 10.9 -> 7.8, more memory with many cores), measurements of direct functions, tools/count-instructions, fuzzer for exact numbers and R7RS (some 14000 R7RS programs, 0 differences from Gambit beyond make-list and number->string). Everything passes. REVIEWED replay: exploring all schedules, recording and replaying, going back in time
- 14:29 FOUND (fast-cycle): with -s compiled code executes the same number of instructions within 1% (word-count 2%); the loss is in the collector, which scans the library's static data at each collection (+6.9% where little is alive), and in calls of library procedures. Being removed, then -s becomes the default. REPORT exact numbers: large integers level with Gambit or faster, 2.5 to 7 times GMP. Checking: files.scm, ports flushed at the end, radix (637e012, branch candidate); replay waits for it. START flonum loops with exact numbers and in R7RS
- 14:38 FAILED candidate 637e012 (files + radix), not merged. (1) %finish defined twice, in files.scm and integers.scm, after my merge: run-program fails; found by the replay agent. (2) R7RS shows the reason of a file error with bars. (3) an outdated expected text. (4) memory-repl: a defect in main itself: after one out-of-memory error, the next can be fatal (main 5c85348 with TOWER_MEMORY=600: status 70, 2 of 2 runs; right at 380, 400, 420, 500, 700). Whether the smaller collections (nursery) brought it is not known yet. START repairs: branches memory-limit and example; main stays at 5c85348
