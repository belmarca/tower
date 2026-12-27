# Arrays: what we could build

A proposal of 26 December 2026, after the user's question about numpy, JAX, BLAS, LAPACK and array languages. Built so far: vectors of raw doubles
(`lib/srfi/160/f64.sld`, branch `types`) and the experiment below.

## What an experiment says

`bench/arrays`, on a busy machine (8 cores, load 15), least of several runs; numpy 2.4.6 with OpenBLAS 0.3.34. The low-level procedures were written by hand.

| | numpy | plain loop in Tower | low-level procedure | the same, `-O3 -march=native` |
|---|--:|--:|--:|--:|
| r = a\*b + 2.5\*c - a, 10 000 elements, µs | 26 | 34 | 14 | 5 |
| 1 000 000 elements, µs | 9186 | 2135 | 1321 | 1434 (memory is the limit) |
| product of 512 x 512, ms | 10.4 | 185 | 68 | 29 |
| the same with `dgemm`, one core, ms | | | 8.3 | |

- **Whole expressions beat numpy**, which makes an array for each intermediate result.
- **BLAS cannot be beaten by simple loops**, and calling it costs nothing: host code gets the address of the raw doubles (type `any`, HOST.md), and the
  collector does not move them during a call that does not let other threads run.
- **Our plain loops were 2 to 6 times slower than they need be.** Since 27 December, the compiler makes the tests of up to 1024 rounds at once
  (src/counted.scm), and gcc vectorizes the rest. The plain loops then need 7 us, 1.3 ms and 45 ms; with `-O3 -march=native` 4 us, 0.9 ms and 19 ms.

`examples/blas` wraps four routines of BLAS and LAPACK in an R7RS library of 46 lines: `dot`, `axpy!`, `matrix*`, `solve`. For 500 x 500 on one core, by turns
with numpy: product 8.7 and 8.5 ms, a system of equations 5.8 and 5.8 ms.

## So, in this order

1. **Counted loops as fast as low-level procedures**, for all programs: done for vectors of doubles. Next: loops that count down, or have an `if`,
   and sums: gcc may not change the order of additions of doubles, so a dot product is not
   vectorized, and 10,000 elements need 11 us. A program would have to say that any order will do, as numpy's sums and BLAS suppose.
2. **`(tower blas)` and `(tower lapack)`**: the calls themselves, about 30 to begin with, more made from their signatures by a macro. The names of the libraries
   differ between systems: that is a job for `project.scm`.
3. **An array type**: data, shape, offset, steps; slices, transposition and broadcasting copy nothing. SRFI 231 (Bradley Lucier) has thought this through
   for Scheme, down to lazy arrays; start from its names. Elements: f64, f32, integers, any value.
4. **Notation**, as macros that become one loop nest:

       (array ((i m) (j n)) (sum ((k l)) (* (A i k) (B k j))))       ; indices: Einstein; Tensor Comprehensions
       (each (+ (* a b) c))                                          ; whole arrays, one loop
       ((rank 1 mean) table)                                         ; each row: rank, from APL (Iverson) and J (Iverson, Hui)

   The compiler knows the expression, so it can choose the order of the loops, use BLAS where a product is one, and give parts to several processors.
5. **Derivatives**, as JAX has them: backward through such an expression, as a transformation of its source. Its loops have no side effects but one,
   which makes this much simpler than for all of Scheme.
6. GPUs: a back end of its own. Not now.

Futhark (Troels Henriksen and others) and Dex (Paszke and others, 2021) show how far fusion and index notation go in a compiler.
