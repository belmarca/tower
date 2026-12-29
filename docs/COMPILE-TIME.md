# What gcc does all that time

A build costs some hundreds of seconds of processor time, nearly all of it in gcc. This page says why, what was tried, and what helped (27 December 2026, gcc 16.2, x86-64;
processor time, least of several runs by turns, on a machine with other work; without ccache).

**In short:** our C is not slow to compile. gcc -O2 makes about 25 to 30 KB of machine code in a second, from ours and from C that people wrote. We give it much: the compiler is 26,000 lines
of Scheme and becomes 945,000 lines of C, 37 MB. The headers and macros cost nearly nothing. So only two things help: less code, or fewer passes. gcc's passes earn their time in programs
and in the library, but not in the compiler itself.

## `tower run` after an edit

A program of one line, changed each time; elapsed, median of 10, load 5 to 10 (29 December 2026): 0.22 s before, 0.12 s now. Where the time was, of a run of 0.31 s under `strace`:

| | ms | now |
|---|--:|---|
| our compiler | 70 | |
| gcc: cc1 | 104 | 60 |
| the shell, `mkdir`, `awk`, `xargs`, `cp`, `mv`, `rm`: 25 processes | 70 | one shell; directories and names are changed by calls of the system |
| `ld -r`, `objcopy`, and gcc once more to link | 40 | 20: the same gcc links |

What cc1 did with 120 lines was not our macros (vm.h: 7 ms), nor its optimizer. **gcc 16 takes about 10 ms each time that it goes from a function with `preserve_none` to an ordinary one, or back**: it sets up its tables of
registers anew. 20 segments and 20 ordinary functions take 75 ms one kind after the other, and 610 by turns. In the program there were three low-level procedures, all in line, that gcc compiled once more as functions of their own, for calls from
other parts. There are no other parts, so src/run.scm writes them as `static`, and they are gone. In larger programs it matters less: without `preserve_none`, which we want, parts of the library would take 13 to 15% less, parts of
the compiler nothing.

## The library on demand

A program of one line needs a part of the library, but the compiler read and expanded all of its 640 KB each time: 19 ms to read, 25 to expand (with timers), of some 100 for `--whole`. Now (29 December 2026, src/on-demand.scm) it only looks where each form starts. For

    (define (list-index pred l) ...)

the item is `(define list-index LATER)`: LATER knows the place in the file, and is read and expanded when somebody asks for the value, which the optimizer does for what the program reaches. Forms that define several things or
none that we can name so simply (records, macros, `define-primitive`, `case-lambda`) are expanded at once. The C is the same, byte for byte: `tests/compiler/on-demand.sh` compares it with that of `TOWER_WHOLE_LIBRARY=1`, for ten
programs and for the compiler itself. What we have to know about a procedure without looking into it (is it assigned? can it find variables by name?) is a scan of the text and a short list; each time that the library is compiled, `check-later`
expands it both ways, the last definition first, and compares. If it complains, it says what to do: mostly, that a local variable that is assigned needs another name than a global one.

For `(write 'hello)` with `--whole`, 447 of the 1223 procedures that can wait are expanded: more than remain in the end, as the optimizer reaches the arithmetic of large integers before the analysis
of kinds (docs/TYPES.md) finds that there are none. So it saves about a tenth of the time of our compiler, and 4 of 58 MB, no more.

The REPL, the debugger, `tower record` and the library itself still expand everything.

## The development loop

You change a line of the compiler, the library or the runtime, and want a system that works, soon. `make quick` does this. It was made faster on 29 December 2026.
Seconds elapsed, and in brackets of processor time, with 4 C compilers at once on a machine that was busy with other work (load 14 before, 17 after; so the gain is
rather larger):

| one line changed in | gcc compiles, of 480 parts and the libraries | before | now |
|---|---|--:|--:|
| src/improve.scm: another constant | the part with the line, and the data; for both compilers | 22 (24) | 14 (28) |
| src/backend-c.scm: a call | the same | | 16 (29) |
| src/r7rs.scm | the same, but for one compiler | | 13 (23) |
| lib/base.scm: `iota` | the same, and its part of both libraries | 92 (218) | 16 (29) |
| runtime/c/heap.c | that file | 90 (201) | 16 (22) |
| src/backend-c.scm, so that the C of every procedure is another | the libraries | 255 (711) | 62 (285) |
| runtime/c/vm.h, which all C includes | everything | | 158 (1070) |

What it does:

    src/*.scm, lib/*.scm --(1) build/good/tower-compiler--> build/stage2.c --(2) gcc--> build/tower-compiler --(3)--> its library
                         --(1) the same, side by side ----> build/r7rs.c   --(2) gcc--> build/tower-r7rs     --(3)--> its library

1. **One generation.** The last *good* compiler compiles the sources: the last one that has compiled itself with the same C as result. A compiler that you
   are working on never compiles the next one, so a mistake in it does no harm to that. What comes out behaves as the new sources say, though its own machine code is made as
   the last good compiler does it. So a new code generator does not mean that both compilers are compiled again. There is one limit: `tower run` and the REPL load new code into the compiler
   itself. If you have changed how procedures call each other, or what is in a frame, both must be of one kind: say `make twice`. `make quick` tells you when the
   C of the library is another one.
2. **A store of objects.** gcc compiles only what it has never seen. The directory `TOWER_STORE`, for `make` build/store, has all objects that it made for the compilers, the
   libraries and the programs of the tests; the name of each is a hash of the C of a part, the options, the headers that this C can include, and the version of gcc. So it does not
   matter for which program, in which directory, or when it was compiled: a change that is taken back costs nothing, and a change in runtime/c/heap.c compiles only that file. bin/tower uses it for whole programs, `compile-object` in
   src/run.scm for modules. If it is larger than 1500 MB, `tools/prune` removes what was not used for the longest time. Several trees can share one: `export TOWER_STORE=/some/where`.
   Not kept is what has lines in it (`-g`), and host code that includes other files, or can tell when or where it is compiled (`__TIME__`, `assert` ...).
3. **The libraries**, if their C is another one.

For 2 to work, the C of a procedure must depend on nothing but the procedure: [PERFORMANCE.md](PERFORMANCE.md#parts) lists what had to change. The data of the whole program are the exception, always
compiled again: so they are in assembler, 0.6 s instead of 4 to 5.

**`make` proves** that all this comes from nothing. It does what `make quick` does; then the new compiler compiles itself (`make twice`), until the C is what it was made from; and meanwhile the seed, on one processor,
writes the same C from the same sources, which is compared at the end. That is the same proof as before: a compiler made from the C that the seed has written writes this C again. Only the order is another
one, so nobody waits for the seed. Without a good compiler, as in a new clone or after `make fresh`, the seed comes first. That is also the way if the compiler is to use something that the last
good one does not know.

**`make check`** uses the same store. With `-j6` and `JOBS=3` on the busy machine (load 16 to 35), the first one after a change of vm.h took 1771 s of processor time, as 1596 objects were new; the
next one 512 s, 2:12 elapsed. Then we looked where those 512 s went: half of them in gcc, for the same C as before. Now they are 217 s, and 27 s elapsed (`-j8`, `JOBS=4`, load 8), if
nothing is new; with 823 new objects 719 s, 1:22 elapsed. What had to change:

| what gcc compiled again each time | processor time | now |
|---|--:|---|
| whole programs of the host interface, the low-level procedures, threads: one command for gcc with all of the library | 130 s | `bin/tower`, with the store; the plain command is in `make check-long` |
| programs with warnings, which are not kept, as a warning should be seen each time | 60 s | the program is made again, from parts in the store |
| host code | 58 s, contained in the first | a part is kept if it has included no file of others |
| what counts tests (`tools/count-checks`, as `CC`) | 15 s | says with `-v` which version it is, so its objects have a name |

What is left are some 330 starts of the compilers for the core and 130 of that for R7RS (some 60 s), 18000 processes of the shell (40 s), Python (30 s), the linker (25 s), and the programs of the tests themselves (20 s).

    make quick      while you work              make twice     after a change of conventions
    make            before you commit           make fresh     when the last good compiler is of no use

## Where the time goes

| file | lines | machine code, KB | only syntax, s | -O0 | -O1 | -O2 | KB in a second, -O2 |
|---|--:|--:|--:|--:|--:|--:|--:|
| part 59 of the compiler | 4065 | 27.7 | 0.06 | 0.25 | 0.62 | 1.09 | 25 |
| part 130 of the compiler | 6563 | 40.8 | 0.08 | 0.38 | 0.87 | 1.49 | 27 |
| seed/seed.c, written by hand | 2366 | 44.7 | 0.05 | 0.21 | 0.66 | 1.42 | 31 |
| runtime/c/heap.c, by hand | 970 | 12.6 | 0.08 | 0.16 | 0.28 | 0.46 | 27 |
| `_num.c` of Gambit, generated | 118,474 | 759 | 1.9 | | 15.7 | 31.5 | 24 |

- **Reading** (headers, macros, declarations, syntax) is 5% of -O2. vm.h alone takes 0.01 s for each part, so a precompiled header could save 1% at most. Half of the lines of a part
  are declarations; they cost next to nothing.
- **The passes** have a flat profile (`-ftime-report`): value ranges 6%, dominators 6%, registers 3%, and some fifty others with 1 to 3% each. None is unusually slow on our C.
- **Part 0**, the tables of data, is all reading: 119,000 lines in 5 s for the compiler, 2% of its time.
- **Nothing is far from linear**, as parts are small. The exception is known: all code at top level is one procedure; the 145,000 lines of Gerbil's took 81 s, 1800 lines
  in a second instead of some 4000.
- A small R7RS program with `--whole` takes 20 s, as 75,000 lines of the library come with it; -O1 12 s, -O0 5 s. Linked with the compiled library it takes 0.2 s in gcc, and as much to link.

**Why so much C?** A segment has all the code that can be reached from where it starts, up to the next calls. So what follows a call exists in several segments: 42% of the lines in segments of
the compiler are also in an earlier segment of the same procedure (25% in a small program with the library). That is on purpose, and measured: gcc compiles each copy knowing what
has happened before (docs/PERFORMANCE.md, "Long procedures"; docs/DIRECT.md, "Leaves").

## What was tried

| | gcc's time | run time |
|---|--:|---|
| **The segments behind leaves that stop only in rare cases are rare**: no copies of loops and joins | C of the compiler -7% | the same: at most 0.1% more or fewer instructions in the 12 programs of bench/real and 10 of bench/ |
| **The compiler itself with -O1** | 241 to 137 s, with the line above | the compiler is as fast: 1.35 s for itself, before 1.38 |
| **The compiler itself with `--small`** (29 December) | -26%, on top of that | 0 to 6% slower for itself. [LOWER-IR.md](LOWER-IR.md) says what it does |
| The library with -O1 | -42% | **1.8% more instructions**, json and rsa 6%: no |
| Without `gcse`, `tree-pre`, `thread-jumps` and passes between procedures (`ipa-*`) | about -14%, a guess from the single ones | **12% more instructions**, diff 35%: no |
| Without one pass: `tree-vrp`, `tree-dominator-opts`, `thread-jumps`, `schedule-insns2`, `ipa-*` | -9, -5, -4, -4, -3% | not measured one by one; after the line above, not worth it |
| Options on the command line instead of `#pragma GCC optimize` in vm.h | 0 | |
| Rare segments marked `cold` | 0 | |
| Rare segments with `optimize("O1")` | -5 to -9%, on a busy machine | not measured; gcc's manual wants this attribute for debugging only |
| Rare segments left out: the most that could be won there | -16%, on a busy machine | |
| All traps left out, and with them the tests: the most that could be won there | -19% | wrong programs |

The compiler's 241 and 137 s are from 14 of its parts, by the size of the C. clang was not installed, and not tried. Linking takes 0.2 s: a faster linker would not be noticed.

gcc's manual recommends -O1 "for large machine-generated code", as a balance of compile time and memory ("Options That Control Optimization"), and Gambit compiles its C with -O1, as that
"often generates better code" from it (INSTALL.txt). For us -O1 is right for the compiler, not for the library.

## What could still help

1. **Tests.** (Since 29 December, the store of objects helps: what has not changed is not compiled again.) gcc's time there is mostly the library, compiled again for each set of options, and programs with `--whole`. Where a test asks whether the result is right, and
   not whether -O2 is, `OPT=-O0` takes a quarter of the time of -O2, `-O1` 60%. Compiling the same library once for all parts of a suite helps more than any option.
2. **Code at top level** as several procedures, for very large programs: the only thing that is worse than linear.
3. **The compiler twice.** build/tower-r7rs contains the whole of build/tower-compiler. 65% of the text of the segments is the same, but only 30 of 190 parts, because names of variables and constants
   have numbers that depend on the rest of the program. If they did not, up to half of one compiler need not be compiled: some 60 s (a guess). Not small. (Now they do not, but
   for constants that are no strings; see "The development loop".)
4. **Segments and ordinary functions apart** (planned, not built): each change between them costs gcc 16 some 10 ms, see "`tower run` after an edit". One kind after the other in a part, or fewer ordinary functions.
5. **Kinds before the optimizer** (an idea): a program without large integers has the library's arithmetic for them expanded, optimized and lowered before src/kinds.scm finds that it is not needed. To know it
   earlier would save our compiler more than all that is done once more for each program.
6. Tried, did not pay: a compiled header for vm.h (3 ms), a first collection at 64 MB instead of 4 (107 becomes 100 ms for `(write 'hello)`, but 64 MB become 92).
7. Not recommended: fewer copies in hot code, or fewer passes for programs. Both cost run time.

## Open

No times of programs were measured, only instructions; the compiler is the exception. Not tried: clang, the options one by one at run time, and where exactly the suites of `make check` spend
gcc's time. The numbers for rare segments with `optimize("O1")` and for those left out were taken while the machine was busy, from two to four parts, and are good to some 5%.
