# Fast complex numbers

**Language: Tower Scheme and R7RS.** The core language has no complex numbers. [Which language?](LANGUAGES.md)

    (define (escapes? z0 n)
      (let loop ((z z0) (i 0))
        (cond ((> (magnitude z) 2.) i) ((= i n) #f) (else (loop (+ (* z z) z0) (+ i 1))))))

If `z0` is known to have two flonums as parts, `z` is two C doubles here, and the loop allocates nothing. What a complex number is, and which
operations can make one, is in [R7RS.md](R7RS.md); this is about their speed.

## The object

R7RS lets each part be exact or not by itself. Nearly all have two flonums, and these are objects of kind 21:

    [header: 21, 2][real part][imaginary part]          two raw doubles

Chez Scheme has the same, its `inexactnum`.

- *Any other* (`1+2i`, `1+2.5i`) is a record `%mixed` of lib/r7rs/complex.scm, as all of them were before. An imaginary part that is an exact 0 is
  not possible in either: that is a real number.
- *There is one form for each number*: `%rectangular` decides. So for two of kind 21 `eqv?` compares the contents, bit by bit, as for flonums.
- *The collector* does not look inside of kinds from 16 on, so nothing had to change there.
- *A constant* in a program is static data. `write`, `describe`, SRFI 69, `eval`, the REPL and the debugger ask with `%complex?`, which knows both.
- The seed has none: no source of the compiler has a complex constant.

## Three ways to compute

1. **In line**, where the compiler knows the types: below.
2. **In the slow path of `+ - * / =`** (lib/exact.scm). `%exact+` asks for integers, flonums, ratios, and then for two objects of kind 21,
   just before the call that used to be next. Then `%on-complex` has a row for one of them with a flonum or a fixnum.
3. **`%on-parts`**, the general way with `%exact+` for each part, for all others. It defines what the other two must give.

An exact 0 is the difficulty, since a real number has it as imaginary part. For `*` and `/` it is no factor at all: `(* 2. +inf.0-1.i)` has no nan. For `+` and `-`
it becomes `0.`, so that `-0.` plus an exact 0 is `0.`; and `(- z)` is not `(- 0. z)`. Division is Smith's algorithm (CACM 5, 1962), as before, in the same order
of operations; so is `magnitude`. In C they are `quotient_real`, `quotient_imag` and `complex_magnitude` in runtime/c/vm.h.

## The compiler

The same machinery as for flonums, with one more type; the new part is src/complex.scm.

- **Types.** `complex` is an object of kind 21: the result of `%flcomplex`, a constant, `make-rectangular` of two flonums, arithmetic with one, and
  so on. src/places.scm finds it for parameters, results and fields of the whole program, as any type. `real` is any number that is not complex: after `(< x y)`
  both are, or there was an error. With it, the sum of a flonum and a `real` is a flonum also in programs that use complex numbers.
- **Expansion.** `complex-call` replaces a call of `%exact*` by operations on doubles and one `%flcomplex`, if one operand is `complex` and the other
  is, or is a flonum or a fixnum.
- **Parts.** `(%flreal z)` of a z whose `%flcomplex` is in sight is that double. So `(+ (* z z) z0)` makes one object, not two: nobody needs the first.
- **Loops and joins.** `complex-as-doubles` makes two parameters of one that is always `complex` and whose parts are used. It does not if the number itself is used,
  too, and all come from objects that are there already: that would make objects again. Parts of what a loop does not change are loaded before it, if it calls nothing.
- **As late as possible.** If the number itself is needed on one way only, for a call, a store or a result, it is made there (`place-object`).
- **Operands of unknown type.** A program that asks for complex numbers itself (it imports `(scheme complex)`, has a complex constant, or uses `make-rectangular` or
  `make-polar`) gets a test in line before the slow call. Joins are split by type: they had a version for flonums, and now have one for complex numbers.
  Others do not get this; they call as before.

src/ir-check.scm proves that what an operation takes as a double is a flonum. With `TOWER_CHECK_TYPES=1` the claims of places.scm are tested when the program runs; with
`-DCHECK_HEAP` each access to a part tests the kind.

## What it gains

Instructions in millions (`tools/count-blocks`: the program and the library, and the runtime in C), and seconds: the least of 5 runs, old and new by turns, on a
machine with other work (load 11 to 15), so only the relations mean something.

| `tests/numbers/complex-kernels.scm`, argument 300 | before | now | with separate real parts |
|---|--:|--:|--:|
| Fourier transform, 4096 points, 300 times | 1.99 s | 0.22 s | 0.24 s |
| polynomial of degree 7, 10000 points, 300 times | 4.15 s | 0.50 s | 0.66 s |

Being faster than with separate parts is no general rule. We think that it is because a vector of complex numbers takes one load and one test of
the type for each number, where two vectors take two; this was not measured by itself.

mbrotZ of [ecraven's benchmarks](../bench/ECRAVEN.md) (a set of Mandelbrot, with complex numbers), 1000 times: on a quiet machine, before this work, 8.5 s, and Chez Scheme
4.1 s. Now 0.8 s, but measured on a busy machine (load 20), where Chez needed 13.6 s: so at least 5 times as fast as Chez, and how much exactly is open until it is
quiet again. In instructions, for 20 times and the start: 3261 million before, 70 now.

Programs without complex numbers pay nothing. All twelve programs of bench/real were counted: from 0.2% less (squeeze, as `expt` asks for fixnums and flonums first) to
0.00002% more (minilang, 600 instructions of 3819 million, in no procedure in particular). bench/control gives the same for every kind; the core
programs of bench/ that we compared (nbody, matmul, spectral-norm, quicksort, sha256) have the same C, but for the numbers in names.

## Tests

- tests/numbers/complex-corners.scm: 253457 results with zeros of both signs, infinities, nans, and numbers near the largest and the smallest. The three ways
  must agree, and all were compared once with the compiler before this work: the same, but for the sign of nans, which is not compared.
- tests/numbers/complex-kernels.scm: the two programs above give the same numbers both ways, to the last bit.
- Both also with blocks of 32 KB and `CHECK_HEAP`, with the types tested, and with sanitizers: the corners, which have threads, for races; the kernels for addresses
  and undefined behaviour. All this is part of `make check-numbers`.
- tests/numbers/complex.py, against Python; tests/r7rs/6.2-complex.scm, by default and with `--r7rs`; Chibi's tests.

## Rejected

- *Two doubles for all complex numbers*, with a mark for exact parts: `1+2i` must stay exact, and its parts may be large integers.
- *A pair of tagged flonums* in a record: no new kind, but a test and a conversion for each part, and boxes for unusual magnitudes.
- *C's `double _Complex`.* Its product repairs nans to infinities (C11, annex G) and calls a function for it, so the results would differ from today's (GCC: `__muldc3`).
- *Tests in line in every R7RS program.* The code would grow for a case that most programs never see.

## Open

- `(let loop ((sum 0) ...) ...)` that adds complex numbers: the first value is a fixnum, so the variable is of no single type and stays a word. `0.+0.i` instead is fast.
- `(vector-ref v i)` of a vector of complex numbers tests the type each time. A `c128vector` (SRFI 160) would hold raw parts; it does not exist yet.
- `sin`, `exp` and the others of a complex number use the general way, with an object for the result.
