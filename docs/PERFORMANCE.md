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

The last five rows were measured under a heavy load (10 and more), two or three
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

## Dead ends

- **Leaving garbage in unused argument registers**, instead of zeroing them with three
  `xor`: GCC then copies some live register into them. One instruction saved per
  jump, not three.
