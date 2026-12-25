# Performance: what was tried

User time in seconds, best of several interleaved runs of old and new programs.
The machine is shared: compare columns of one row, not rows. Instructions were
counted by single-stepping small runs with `ptrace` (the kernel does not let us
use the hardware counters).

| change | programs | before | after | C -O2 |
|---|---|--:|--:|--:|
| a deep stack no longer forces a collection (see RUNTIME.md) | list-ops | 5.3 | 0.65 | 0.47 |
| arithmetic with one known flonum is done on doubles; numbers only used as doubles are doubles | matmul | 2.27 | 0.92 | 0.24 |
| | mandelbrot | 1.24 | 0.34 | 0.28 |
| the same, and record types are checked once on each path | nbody | 4.36 | 1.97 | 0.27 |
| flonum tag added after the rotation, `-fno-math-errno` | nbody | 1.89 | 1.77 | 0.26 |
| first iteration of indexing loops done separately, facts kept at joins | matmul | 1.36 | 0.91 | 0.35 |
| | sieve | 0.52 | 0.45 | 0.34 |
| recursion made a loop, specialization for a known procedure argument | matmul | 1.04 | 0.70 | 0.28 |
| | list-ops | 0.53 | 0.43 | 0.59 |
| | spectral-norm | 2.12 | 1.91 | 0.26 |
| returns that take no more space than the frame they pop do not test for it | fib | 2.54 | 2.36 | 0.40 |
| | ack | 1.13 | 0.95 | 0.25 |
| procedures that only compute are inlined up to a size of 40, not 14 | sha256 | 6.40 | 3.03 | 0.79 |
| | spectral-norm | 1.88 | 0.61 | 0.26 |
| loops up to a size of 150, not 40, have their first iteration done separately | sha256 | 3.03 | 2.43 | 0.79 |
| | spectral-norm | 0.61 | 0.55 | 0.26 |
| procedures whose recursion is a tree also become C functions, see [DIRECT.md](DIRECT.md); fib 38 | fib | 0.67 | 0.31 | 0.17 |

All rows from the sixth on were measured under a heavy load (10 and more), two or three
runs each: trust the direction, not the digits.

## Why it works

- **One known flonum is enough.** `(+ sum t)` with `sum` a flonum gives a flonum
  whatever `t` is, so only `t` needs a test and a conversion, and the result stays
  in a register. The back end sees this without help: `sum` is a C `double`.
- **Demand.** In `(+ sum (* x y))` the product might be a fixnum, but nobody can
  tell: it is only used as a double. `sweep` walks backwards, so it knows.
- **`%trap` does not return.** The compiler used to generate a frame and a join
  point after each one, which hid what a record access had proved.
- **`rotl(bits, 4) + 3`** and `rotl(bits + (3 << 60), 4)` are the same for all
  valid words, but only the first needs no 64-bit constants.
- **Peeling** is hoisting for free: no analysis finds the invariant checks. The first
  iteration makes them, and the type pass already knows how to remember. It is
  done only for small innermost loops that index something that does not change.
  The inner loop of matmul went from 57 to 36 instructions.
- **Specialization.** `(define (map1 f l) ...)`, which passes `f` along unchanged, becomes
  a procedure containing a loop in which `f` is free. A call with a known `f` gets
  its own copy, and there the call to `f` is inlined. The library needs no
  special versions of anything. The compiler's own C code grew by 9%, its speed
  did not change.
- **Leaves.** What a call costs is mostly what surrounds it: a frame, saved variables, types
  forgotten. A procedure without calls and allocation is worth more inline than its
  size tells. The compiler's C code grew by 0.4%; raising the limit for all
  procedures to 28 would have cost 8%, for less.

## Placement

The same machine code of fib takes 0.45, 0.50, 0.53 or 0.54 s when it starts 0, 16, 32 or 48 bytes
after a multiple of 64 (fib 37, minimum of 25 interleaved runs, Ryzen 6850U). That is more
than most changes above bring. So: a difference below 25% in one small program says nothing
by itself. Count instructions, or compare at equal offsets.

## Parts

GCC takes nearly all the time of a build, so a large program is divided into parts for it to compile at once: a new one
begins when the last has more than 90000 characters (`part-size` in src/backend-c.scm). With 250000 characters, the
longest part of a small program took 7.0 s; now it takes 3.3 s, for 2% more processor time (213 and 217 s for 16 programs
in bench/). The compiler itself: 7.1 and 3.9 s, for 9% more (164 and 177 s, best of 3), as GCC reads the 1 MB before the
first part 76 times instead of 29.

| seconds for all of GCC, by number of processors | 1 | 2 | 4 | 8 | 16 |
|---|--:|--:|--:|--:|--:|
| `tower --whole fib.scm`, parts of 250000 | 13.4 | 7.8 | 7.5 | 7.5 | 7.5 |
| parts of 90000 | 13.4 | 7.3 | 4.3 | 3.7 | 3.7 |
| the compiler, parts of 250000 | 163.5 | 83.5 | 43.6 | 23.1 | 12.5 |
| parts of 90000 | 177.5 | 89.6 | 46.0 | 24.0 | 13.3 |

(Calculated from the processor time of each part, as if no other program was running.)

What stands before the parts is compiled with each: declarations, low-level procedures and direct functions. The last two
must be there for GCC to inline them: nqueens executed 9.3% more instructions when the caller of a direct function was in
another part. With them, the programs in bench/ execute the same instructions as with large parts, but for at most 72 at the
start; fib 0.1% and binary-trees 2% less, as GCC inlines more levels of the recursion, for 10 and 7 KB more code.
(`threads` varies by several percent from run to run.)

**Could a change compile only its part again?** Not yet: a module is one part, and in a program nearly all parts
change. This was measured with a prototype, a script that divides the C of a module, for three modules: `pages` (117 lines) and
`markdown` (308 lines) of examples/site, and src/backend-c.scm (1063 lines). Why all parts change, and what helps:

| what depends on the rest of the program | then |
|---|---|
| numbers of variables and labels, and those of `gensym` | they start anew in each procedure (done) |
| direct functions, if they are only in the part that defines them | each part has them (done) |
| places in `data[]` and `symbols[]`: a new constant moves all that follow | names, which the part with the data defines |
| the declarations before the parts | the hash of a part includes only those it uses |
| where a part begins: after one longer procedure, up to 5 others begin elsewhere | a part ends after a procedure whose name has a certain hash |

With all of this, and 16 parts, so many must be compiled again (in brackets, their share of the code), besides the one with the data:

| change | pages | markdown | backend-c |
|---|--:|--:|--:|
| the body of a procedure | 1 (12%) | 1 (5%) | 1 (7%) |
| 1 or 30 lines inserted | 0 | 0 | 0 |
| a new procedure | 1 (4%) | 2 (10%) | 1 (2%) |
| a new procedure and a call of it | 2 (12%) | 4 (23%) | 2 (9%) |
| a string constant | 1 (2%) | 1 (6%) | 1 (7%) |
| a longer quoted list | 0 | 0 | 0 |
| a procedure that our compiler inlines | 4 (33%) | 6 (60%) | 4 (33%) |

Without it all 16 are, except after 1 line (none), after 30 lines (none, but 15 in backend-c) and for the longer list (11, 9 and 16).
Processor time of GCC in seconds, with parts of about 30 KB in the order of the file, the part with the data included:

| | all as one | body | 1 line | new procedure | and a call | inlined procedure |
|---|--:|--:|--:|--:|--:|--:|
| pages | 1.9 | 0.9 | 0.2 | 0.7 | 0.7 | 1.6 |
| markdown | 5.2 | 0.8 | 0.3 | 0.75 | 1.2 | 4.7 |
| backend-c | 9.8 | 1.0 | 0.5 | 1.1 | 1.1 | 1.7 |

A module compiled for the first time costs 4 to 10% more in parts of 45 KB, and up to 23% more in parts of 30 KB.
The machine was busy; differences of 5% mean nothing.

## Dead ends

- **Late space tests** (branch `space-tests`). In `(+ (fib ...) (fib ...))` of an R7RS program only the
  path for flonums takes space, for a box, and yet every return tests. Testing on that path
  only, by putting the popped frame back, saves 5 of 44 instructions for each call of fib, about 6% of
  the time. It works, but takes 75 lines of analysis to know where one may still go back.

- **Leaving garbage in unused argument registers**, instead of zeroing them with three
  `xor`: GCC then copies some live register into them. One instruction saved per
  jump, not three.
- **A higher inline limit for all procedures** (20, 28, 40): the C code of the compiler grows by
  2.5%, 8%, 9%. Of sha256, spectral-norm, nbody and bytecode only the first two gain,
  and these gain as much from the limit for leaves.
- **Shifts and wrapping operations without type tests** (sha256): fewer checks to read, but no
  difference in time, 1.07 and 1.05 s.
- **Keeping `rbp` out of the C compiler's hands** (`-ffixed-rbp`), as segments save it only for
  calls on their slow paths: 5% fewer instructions in ack, none in fib, no difference in
  time beyond the noise. bytecode was 24% faster in one run and 6% in the next, with the same
  number of instructions: that is the placement of the code, not the flag.
