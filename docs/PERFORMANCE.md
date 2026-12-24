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
