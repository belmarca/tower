# Loops with flonums, where numbers can be anything

In a file with `(exact-numbers)` ([NUMBERS.md](NUMBERS.md)), the programs of bench/ with flonums took 1.9 to 7 times as long as in the core.
Now they take 0.8 to 1.6 times as long. Core programs have the same C as before. Three programs need more instructions: sha256 with exact
numbers 2.2%, quicksort 1.0%, and word-count in the core 0.44%; in the times this was lost in the noise. This page says how it works, what it costs, and why
such files take twice as long to compile.

## Why they were slow

    (define (sum v n) (let loop ((i 0) (s 0.0)) (if (= i n) s (loop (+ i 1) (+ s (vector-ref v i))))))

In the core, `(+ s x)` is a flonum if `s` is one, or else an error. So `s` stays in a register. In a file with exact numbers, `+` is a test
for two fixnums, a test for two flonums, and a call of `%exact+` for all other cases. The result of that call could be anything, so `s`
could be, and each iteration made a word of the double, only to test it and take it apart again.

## Three changes

All in `src/improve.scm`, where types are followed along each path, but for the second.

1. **The call has a type.** `%exact+ - * /` return a flonum if one operand is one. That is the rule of the language for all other numbers,
   too. With it, `s` above is a flonum on all paths. If both operands are known to be flonums, or one is and the other is a small constant,
   there is no call at all. This also replaces a trick of `src/r7rs.scm`, which multiplied the result by 1. to say the same.
2. **Rare calls do not count** when `src/optimize.scm` measures whether a procedure is small enough to be specialized for a known argument.
   For inlining they already did not. Without this, spectral-norm calls a closure for each element, unlike in the core.
3. **A version for flonums.** If neither operand is known, `(* x y)` is a flonum on one path, and a fixnum or the result of a call on the
   others. Where the paths join, what follows now exists twice: once for the flonum, which stays in a register, and once for all else:

        join_10871:                      /* x * y was a flonum */
            double t = sum + v;
            k = k1; sum = t; goto loop;
        join_10407:                      /* it was something else */
            if (IS_FLONUM(v)) ... else ... call %exact+

   In the version for flonums, rule 1 makes flonums of all that is computed from this one. So a formula tests its operands as they come,
   and then runs with doubles.

That copies code, so it is limited: not more than 400 operations in each procedure (`split-limit`); never a loop; not if the number is
used as an index later on; and only in procedures where a flonum constant or an operation on flonums occurs. Programs
with integers only stay as they were.

Where the budget is used up, or what follows is longer, most often only the next operation uses the number, and then all paths join
again. Then only that one gets two versions (`narrower-join`). And code that no path can reach any more, such as the call for unusual
operands where the types are known, is dropped before its types are mixed with those of the others. With both, spectral-norm in R7RS
executes 13% fewer instructions, and nbody, matmul, mandelbrot and fib the same to within 0.6%.

A fourth change is in `runtime/c/word.h`: GCC is told that a flonum is most often in the word itself, not in a box, as `TO_DOUBLE` already
did. Before, mandelbrot's inner loop took between 0.7 and 1.1 s, for the same machine code at different addresses.

And one thing was lost on the way and had to be repaired: the operands of an error. Arithmetic at the end of a procedure was a tail call of
`%exact+`, which leaves no trace of the procedure. In R7RS programs, the multiplication by 1. had prevented that, by accident. Now such a
call is never a tail call, and its operands stay in the frame, in all files with exact numbers:

    error: +: not both numbers: "five" 6
      0 in %exact+ (lib/exact.scm:83)
      1 in total (z.scm:2): x = "five", _ = 6

It returns, so loops still need no stack (`tests/numbers/space.scm`).

## What it gains

Seconds of processor time, median of 8 interleaved runs, on a busy machine. "Before" is commit 637e012, from another series on the same
afternoon. The changes for errors, above, came after these measurements; they are on the slow path only.

| | core | exact, before | exact, now | now / core |
|---|--:|--:|--:|--:|
| mandelbrot | 0.58 | 4.09 | 0.55 | 0.95 |
| spectral-norm | 1.33 | 5.46 | 1.45 | 1.09 |
| matmul | 1.79 | 6.05 | 2.80 | 1.57 |
| nbody | 5.15 | 9.68 | 4.24 | 0.82 |

matmul keeps a distance because of its index, `(+ start k)`: the sum could overflow, so nothing is known about its type, and it is tested
again when it is used. With C changed by hand, so that the integers are tested once before the loop, 1.89 s are left of 2.72.

R7RS programs gain from the third change. They already had a remedy for simple loops:

| | core | R7RS, before | R7RS, now |
|---|--:|--:|--:|
| mandelbrot | 0.56 | 0.57 | 0.55 |
| spectral-norm | 1.29 | 9.35 | 8.65 |
| matmul | 1.73 | 3.00 | 2.75 |
| nbody | 5.02 | 6.38 | 5.03 |

spectral-norm was still slow there, because `src/r7rs.scm` had an expansion of arithmetic of its own: a nested expression existed twice,
once for flonums only, and once with all tests. So the procedure that computes an element was too large to be inlined, and `quotient` was
always a call. Now both languages share one (`src/arithmetic.scm`), and it takes 0.42 s instead of 1.45 (n = 1000; the core: 0.28), and the
compiler is 111 lines shorter. Other programs gain as well: [R7RS.md](R7RS.md).

## What it costs

Instructions of whole programs, small inputs, one processor, main without these changes against the same with them (core: 8d76756 and
7c2d24e; exact: e1c4ebc and 574c7b4).

**Core.** The C of all programs in bench/ is the same, byte for byte. Only the hint in `word.h` could make a difference:

| program | instructions, before | now | |
|---|--:|--:|--:|
| word-count | 7 115 803 | 7 147 164 | +0.44% |
| nbody | 4 403 242 | 4 403 262 | 0 |
| spectral-norm | 2 865 024 | 2 865 023 | 0 |
| the 13 others | | | the same number |

The machine code is the same size, within 100 bytes.

**With `(exact-numbers)`**, though most need it for nothing:

| program | instructions, before | now | | lines of C, before | now | machine code, before | now |
|---|--:|--:|--:|--:|--:|--:|--:|
| sha256 | 35 259 010 | 36 026 734 | +2.2% | 50 939 | 51 114 | 945 KB | 951 KB |
| quicksort | 2 447 442 | 2 472 722 | +1.0% | 44 388 | 44 460 | 837 KB | 839 KB |
| word-count | 7 189 727 | 7 196 818 | +0.10% | 46 691 | 46 803 | 877 KB | 880 KB |
| binary-trees | 1 626 049 | 1 627 393 | +0.08% | 43 063 | 43 125 | 820 KB | 821 KB |
| fib | 5 894 150 | 5 894 150 | 0 | 42 008 | 42 061 | 799 KB | 800 KB |
| ack | 4 233 348 | 4 233 348 | 0 | 42 182 | 42 239 | 798 KB | 799 KB |
| sieve | 2 439 274 | 2 439 274 | 0 | 42 580 | 42 628 | 806 KB | 807 KB |
| list-ops | 1 467 620 | 1 467 610 | 0 | 43 519 | 43 592 | 821 KB | 823 KB |
| closures | 1 661 505 | 1 659 345 | -0.13% | 42 962 | 43 022 | 815 KB | 817 KB |
| fannkuch | 773 544 | 772 510 | -0.13% | 43 589 | 43 646 | 824 KB | 826 KB |
| bytecode | 29 357 017 | 28 856 631 | -1.7% | 45 747 | 45 870 | 857 KB | 861 KB |
| nqueens | 538 932 | 495 964 | -8.0% | 43 205 | 43 256 | 814 KB | 815 KB |
| matmul | 5 170 413 | 3 232 066 | -37.5% | 44 088 | 48 610 | 836 KB | 931 KB |
| nbody | 6 530 706 | 3 635 886 | -44.3% | 50 306 | 55 015 | 950 KB | 1116 KB |
| spectral-norm | 9 503 970 | 3 312 725 | -65.1% | 43 982 | 47 510 | 831 KB | 915 KB |
| mandelbrot | 11 696 324 | 2 686 105 | -77.0% | 43 778 | 43 329 | 836 KB | 831 KB |

**What loses.** sha256 (+2.2%), quicksort (+1.0%) and word-count, also in the core (+0.44%). In the times it is lost in the noise: 8 interleaved runs
of sha256 with exact numbers have a median of 6.4 s before and 6.2 now, quicksort 1.67 and 1.62, on a busy machine. There are two causes,
found by combining the C of both compilers with both versions of `word.h`:

- The operands that stay in the frame for errors: all of sha256's 2.2%, and 0.3% in quicksort. They are stored on the slow path only, but GCC
  arranges the registers for both. We think that a value one can see in the debugger is worth it.
- The hint in `word.h`: the rest of quicksort's, and that of word-count, where `equal?` and `hash` ask of each key whether it is a flonum.

We tried to give the hint to fewer tests. Only in `flonum_value`: word-count is repaired, but mandelbrot takes 0.88 s instead of 0.59, nbody
5.7 instead of 4.3. Only in procedures that mention flonums: word-count is repaired, quicksort loses 0.3% only, and three programs keep
their times, more or less (matmul 2.75, then 2.91, with the same number of instructions), but nbody takes 4.62 s instead of 4.25, because
its `move!` consists of `+` and `*` and so mentions none. So the hint stays for all.

bench/threads.scm is not in the tables: it measures itself, on many processors.

**The compiler** (instructions in millions, by `tools/count-blocks`; both compile the same text):

| compiling | main e1c4ebc | now | |
|---|--:|--:|--:|
| the compiler itself | 5722.6 | 5635.3 | -1.5% |
| bench/fib | 337.9 | 338.6 | +0.2% |
| bench/nbody | 362.6 | 361.6 | -0.3% |
| fib with exact numbers | 725.6 | 728.1 | +0.4% |
| nbody with exact numbers | 1110.3 | 907.8 | -18% |

Itself, it has 0.9% more lines of C (326416, before 323429) and 1.1% more machine code. In a first version, compiling itself took 4.1% more:
whether a procedure is small was found out with a copy of it, without the rare parts. Now the walk leaves them out.

## What more there is to gain

We changed the C by hand, so that a loop tests all its operands once, before it starts, and then runs with doubles only:

| | core | exact, now | by hand | plain C |
|---|--:|--:|--:|--:|
| mandelbrot | 0.58 | 0.55 | 0.52 | 0.49 |
| spectral-norm | 1.33 | 1.45 | 0.83 | 0.47 |
| matmul (only the integers, not the flonums) | 1.77 | 2.72 | 1.89 | not measured |

So for mandelbrot this would gain some 5%. For spectral-norm it would gain 43%, and be faster than the core; for matmul 30%. There, the
integers matter: `i`, `j` and `n` are known to be small for the whole loop, so that nothing can overflow. That is an analysis of ranges, not
of types, and it would help the core as well. We did not start it.

Splitting for fixnums, as for flonums, gains little (sha256 5%, ack 1%), for 4300 more lines of C in sha256. Rejected.

nbody is now faster than in the core, since the core does not split. [FLONUMS.md](FLONUMS.md) expects 27% from that there; raw fields in
records gain more.

### Two versions of a loop: an example, for the decision

With `(scheme complex)` imported, mandelbrot executes 84% more instructions. The types are lost at two additions, `(+ (- r2 i2) cr)` and
`(+ (* 2.0 zr zi) ci)`: `cr` and `ci` are parameters, so the result of the rare call could be complex. Then `zr` and `zi` are not known to be
flonums at the jump back, and the whole loop tests its operands. The remedy: a general loop next to the one for flonums, and jumps that bring
something else go there. A guess, not tried: 25 to 40 lines in src/improve.scm, where `specialize-types` now widens the variable, and
twice the machine code for such loops.

## Why files with exact numbers take twice as long to compile

Because of GCC, and because the library for exact numbers is compiled with each program: any `+` could overflow, and then needs it. fib,
processor time on a busy machine, minimum of 3, at 637e012:

| | core | exact |
|---|--:|--:|
| our compiler | 0.11 s | 0.23 s |
| GCC, all parts | 12.6 s | 24.1 s |
| of these, the longest part | 8.7 s | 8.6 s |
| **`tower --whole fib.scm`** | **13.1 s** | **24.4 s** |
| **`tower fib.scm`**, once the library is compiled | **0.76 s** | **0.61 s** |

(That exact is less in the last line is noise.) The exact library adds 17500 lines of C to the 15700 of fib in the core. Half of them, 8600,
are `lib/digits.scm`: products, quotients and conversions of huge numbers. So yes, a program with small integers only that never prints a
large one compiles digits.scm each time.

GCC works on several parts at once. The longest one takes the same time in both, so with four free processors one waits hardly longer for
the exact program; it is the processor time that doubles. (Concluded from the table, not measured.)

**What can be done.** Unless we say `--whole`, the library is compiled once, with the exact part, into an archive in build/. This is the answer for
development: 0.6 seconds. But fib with exact numbers then took 5.1 s to run, and 1.9 compiled as a whole: `src/direct.scm` did not recognize
`%exact+` when it is in another file, so that no such procedure became a direct function. That is repaired: all programs in
bench/ now need as many instructions as with `--whole` ([MODULES.md](MODULES.md#what-it-costs)).

What we did not do:

- Compile the exact library with `-O1`: its parts would take 40% less time, but arithmetic with large numbers would probably be slower (not measured).
- Link programs that are compiled as a whole to a compiled digits.scm. This would save about 5 of the 11 s, a guess from the lines. It
  needs names and constants that are the same in each program. Without `--whole` we have all that already.
