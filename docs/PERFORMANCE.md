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

## Not decided

- **Recursion inlined into itself, once** (fib computes two levels per frame): fib 1.92 -> 1.43 s,
  where Gambit takes 1.36 and C 0.40; ack stays the same. It is the only one of the two
  where Gambit is faster (ack: 1.39 s, Gambit 2.40). It would take 20 lines in optimize.scm, make the C code
  of fib twice as long, and leave frames out of backtraces.
