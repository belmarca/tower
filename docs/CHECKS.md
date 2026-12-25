# No useless checks

DRAFT. The measurements are done with `tools/count-checks`; the design is a plan, nothing of it is built yet.

    (define (sum v) (let loop ((i 0) (s 0)) (if (< i (vector-length v)) (loop (+ i 1) (+ s (vector-ref v i))) s)))

In an R7RS program each turn of this loop asks twice if `v` is a vector, which cannot change; three times if `i` is a fixnum; if
`i + 1` overflows, though `i` is less than a length; and if `i` is less than the length, which was the first question.

## Why the compiler does not see it

`(< i n)` is a test for two fixnums and, for all other numbers, a call of `%exact<`. The call returns to the same place, and there `i`
could be anything. The type pass (`src/improve.scm`) joins what is known on both paths, so nothing is left. But in the C these two
paths are not one: what comes after a call is another segment. So the code in line has forgotten something that is true there.

## Design

1. **Two modes, one IR.** Where the usual path knows more than all paths together, an operation is written twice:
   `(usually S' S)`: S' can take the place of S if no rare call has returned since the procedure (or the loop) was entered. The back
   end writes S' in line, and S in the segments that are reached from the return of a rare call. These exist already. A back end that takes
   S everywhere is right, too.
2. **Loops with needs.** What the usual turn of a loop finds out about variables that it does not change, and about its own from one turn
   to the next, is a list of tests: `(vector? v)`, `(fixnum? i)`, `(>= i 0)`. They are made once, before the loop. If one fails, we enter the
   segment of the loop that asks everything in each turn. This takes the place of peeling the first iteration.
3. **Ranges.** A fixnum has a smallest and a largest value, and may be less than a variable: `i < n`, n the length of `v`. From these:
   no overflow, no test of an index.
4. **One place.** All of this is one walk with the facts of types, which exists: `specialize-types`.

## Never

- No versions of procedures by types, nothing across calls, no profiles.
- Errors are the same, at the same place, with the same variables in the backtrace: a test is only moved if it has no effect and its
  failure only chooses the general loop.
