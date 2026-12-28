# Benchmarks

Pairs of programs, `NAME.scm` in our language and `NAME.c`, that do the same
work with the same algorithm and, as far as is natural, the same data
structures. Both take the problem size as an optional argument, have the same
default, and print the same result.

    bench/run.py                     measure everything, write RESULTS.md and results.json
    bench/run.py fib sieve           only these programs (prints a table, writes no files)
    bench/run.py -i c-O2,tower-c     only these implementations (likewise)
    bench/run.py --check             small sizes, compare outputs only: a correctness test
    bench/run.py --list              what there is, and what is missing on this machine

`--runs N`, `--timeout SECONDS`, `--cpu N` and `--save` (write the files after a
partial run) do what they say. The exit status is 1 if any program fails, prints
something else than the C version, or if an implementation asked for with `-i` is
missing.

Implementations are command templates in [bench.toml](bench.toml); `tower-c` is
ours.

## The programs

| program | what it exercises |
|---|---|
| fib | calls, fixnum `+ - <` |
| ack | calls in tail and non-tail position; recursion some 32000 frames deep |
| nqueens | short lists, backtracking |
| sieve | byte string: strided writes, then a scan; 50 MB |
| matmul | long vectors of flonums, dot products |
| nbody | flonum fields of mutable records |
| mandelbrot | flonum loop variables, no memory |
| spectral-norm | integer to flonum conversion, division, calls of a procedure argument |
| fannkuch | tiny vectors of small fixnums |
| quicksort | large vector of fixnums, recursion, unpredictable branches |
| binary-trees | allocation and garbage collection with a live heap |
| binary-trees-arena | the same, against a C version with a bump allocator |
| list-ops | library `map` and `reverse`, closures passed to them; lists of 10^6 elements, non-tail recursion as deep |
| sha256 | bitwise operations and additions modulo 2^32, byte access |
| word-count | writing a byte string, `substring`, hash table with string keys |
| closures | Church numerals: creating closures, calling unknown procedures |
| bytecode | `case` dispatch, small vectors, an interpreter loop |

## How it measures

- Every program is run N times (5 by default) and the **minimum** of each
  quantity is reported: noise only ever adds time.
- Runs are pinned to one CPU, so a concurrent garbage collector gets no help
  from other cores. Builds are not pinned.
- Times are for the whole process, startup included. Startup matters for
  implementations with a large runtime: subtract the time of a trivial program
  if you care.
- `support/launch.c` starts the programs and calls `wait4`, not Python: Linux
  counts the memory of the process that calls `exec` towards the peak of the new
  one, so nothing would seem to use less than Python's own memory.
  What it cannot remove is its own size, about 1.5 MiB.
- The first run also checks the output against C -O2, and so do the others.
- The geometric mean is over the programs an implementation completed; if some
  are missing it says how many it covers, and such means are not comparable
  with each other. `binary-trees-arena` does not count.

## Has a change made it faster?

    tools/compare-times OLD NEW                     two trees with a built compiler, all programs
    tools/compare-times OLD NEW fib sha256=300      only these, with another size
    tools/compare-times . . --new-opt "-O2 -falign-loops=32" fib       the same tree, other options for gcc
    tools/compare-times OLD NEW --r7rs DIR r7rs/lattice r7rs/all       ecraven's programs, from DIR

`run.py` runs one executable of each program, and is for comparing with C and others. For two versions of ours that is not enough: the same
instructions take up to 21% more time at another address modulo 64, and any change moves code (docs/PERFORMANCE.md, "Placement").
`compare-times` links each program 8 times, so that its code is once at each of the four places in two orders, runs all by turns, and prints
the ratio of the means and how much noise there is in it, or `no difference shown`. The sizes are `time` in bench.toml.

## Fairness, and what to keep in mind

**C is not checked.** Our language checks types, bounds and overflow. The C
programs do not, and use 64-bit `long` where we have 61-bit fixnums.

**What gcc -O2 does to these programs** (seen in gcc 16's output):

- `fib`: gcc inlines the recursion into itself several levels deep, so the C
  program makes far fewer calls than the Scheme one. The ratio is about gcc's
  inliner as much as about the cost of a call. Compare with C -O0 too, which
  makes every call but keeps all variables in memory.
- `ack`: the tail calls become loops; only the inner call remains.
- `nbody`, `sieve` (the initial fill) and small parts of others are vectorized
  automatically with SSE2. The dot products in `matmul` and `spectral-norm` are
  not: that would change the rounding.
- `list-ops`: the function pointers are resolved at compile time; no indirect
  call is left. `spectral-norm` has a separate C function for each of the two
  matrices where the Scheme program passes a procedure.

**Differences between the two versions:**

- `binary-trees`: C calls `malloc` and `free` for every node, which is the
  direct translation, but a C programmer who knows the lifetimes would use an
  arena. `binary-trees-arena.c` does, and is nearly ten times faster. The truth
  about garbage collection lies between the two.
- `list-ops`: the C version frees its lists after each round.
- `word-count`: C looks words up in place and copies a word only when it is new.
  The Scheme program allocates a `substring` for each word and looks it up
  twice (`table-ref`, then `table-set!`), as one would write it. This measures
  our library's hash table as much as the compiler.
- `closures`: in C, structs with a function pointer and captured values, in an
  arena that is emptied after each round.
- `sha256`: C has 32-bit unsigned integers; we mask fixnums.

**Flonum results** are printed as scaled, truncated integers, so that they do
not depend on how an implementation prints flonums. Expressions associate the
same way in both languages and C is compiled with `-ffp-contract=off` (no fused
multiply-add), so the doubles are identical. `nbody` needs a reader that rounds
decimal constants correctly, or nearly.

**The other columns** are for orientation, not a contest:

- *Gambit gsc* and *Guile* run the same source behind a prelude in `support/`
  that defines our primitives with theirs. Both keep all safety checks and have
  bignums instead of overflow errors. Byte strings become `u8vector`s and
  bytevectors. gsc runs with its default C compiler options here, `-O1
  -march=native` and a few more, not the `-O2` of the C programs.
- *Guile* is not measured by default, because it is slow here: about 100 times
  slower than C on the flonum programs, and 63 times on `sha256`. Pinning is not
  the reason (`mandelbrot` hardly gains from more cores); beyond that the cause
  was not investigated, so do not read too much into its numbers. Its hash
  tables get a hash function written in Scheme, because with the built-in one
  `word-count` on bytevectors did not finish in two minutes.
- *Gambit shim* (only with `--check`) interprets the programs with
  `tests/gambit/run.scm`. It is slow, but independent of our compiler.

## Threads

`bench/threads.scm`, best of three runs on a quiet machine with 8 cores, 16 with hyperthreads (2026-12-24, 0dca27a):

| each | 1 processor | 4 | 16 |
|---|--:|--:|--:|
| spawn and join, one at a time | 60 ns | 82 ns | 101 ns |
| 100000 threads alive at once | 496 ns | 336 ns | 565 ns |
| yield, between two threads | 18 ns | 11 ns | 16 ns |
| message through a channel, there and back | 126 ns | 183 ns | 225 ns |
| message through a channel with room for 1000 | 24 ns | 104 ns | 116 ns |
| mutex, lock and unlock | 5 ns | 5 ns | 6 ns |
| fib 32 by 64 threads (computing) | 13.98 ms | 4.32 ms | 2.41 ms |
| trees of 2^16 by 640 threads (allocating) | 0.93 ms | 0.35 ms | 0.27 ms |

Threads that only talk to each other gain nothing from more processors: what they share has to travel.

## A web server

`bench/http` has a web server in Tower and measures it against gxhttpd of Gerbil, Go and Node: `bench/http/README.md`.

## Hash tables

`bench/tables/` has a program for R7RS and (srfi 69) whose keys are strings, symbols and lists, `tables.scm`, and the same with the
tables that Gambit has built in, `gambit.scm`. Both include `program.scm`, and must print the same but for the seconds. `bench/run.py` does not run them.

    tower bench/tables/tables.scm -o tables && ./tables 5                   # each part five times
    gsc -exe -o tables-gambit bench/tables/gambit.scm && ./tables-gambit 5

Seconds, the least of six runs by turns, one core each, but on a machine that was busy with other work (2026-12-25), so only roughly:

| keys | what for | Tower | Gambit 4.9.7 |
|---|---|---|---|
| strings, `string=?` | count a million words, and delete some | 0.55 | 1.44 |
| symbols, `eq?` | the modules that one needs, of 41761 | 0.47 | 0.37 |
| lists, `equal?` | all 181440 positions of the 8-puzzle | 0.37 | 1.37 |

## Counting instructions

On a busy machine, times of small differences say little, and ratios to C cannot be compared with those of a
quiet one. `tools/count-instructions 4 6 PROGRAM...` prints how many more instructions each program executes for argument
6 than for 4. It goes step by step, so only small problems are possible.

For larger ones, and for the compiler itself, there is `tools/count-blocks PROGRAM.scm ARGUMENT ...`: it compiles the program
so that it counts its instructions, those of libc excepted, and prints them on stderr. The top of the file says how, and what to compare.

## Adding a program

Write `NAME.scm` and `NAME.c`, and add a line with a small size for `--check` to
`bench.toml`. Use only what `docs/LANGUAGE.md` describes, do not `include`
anything (the compiler driver adds the library), and print something that
depends on all of the work. Defaults should keep C -O2 busy for some 0.2 s or
more.
