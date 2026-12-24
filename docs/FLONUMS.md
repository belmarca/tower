# Flonums in records and vectors: a proposal

nbody takes 6.9 times as long as in C, more than any other program in bench/. This page says why, what could be done, and what
we recommend. Nothing of it is built; the numbers come from C code that we changed by hand.

## Where the time goes

**Not into boxes.** Our flonums are self-tagged (`runtime/c/word.h`): 0.0 and magnitudes from 2^-255 to 2^257 are in the word
itself. In 1,000,000 steps, nbody makes no box at all. So stores allocate nothing, and the collector has nothing to do.

It goes into finding out, for every operand, that it is a flonum, and into turning words into doubles and back. A step of nbody
takes 6234 instructions, and 556 in C:

| | instructions | |
|---|--:|--:|
| conversion between word and double: rotate, add 3, change the kind of register | 1560 | 25% |
| moves, constants | 1448 | 23% |
| tests of tags | 1221 | 20% |
| conditional jumps, mostly after those tests | 886 | 14% |
| loads and stores of fields and variables | 315 | 5% |
| arithmetic | 280 | 4% |
| tests of type, index, interrupts | 267 | 4% |
| frames, jumps, others | 257 | 4% |

(Counted by single steps; sorted by the kind of machine instruction, so the borders are rough.)

## What each change would gain

Hand-changed C for `attract!` and `move!`; time relative to the present code, median of 15 rounds in random order, on a busy
machine. There, the present code takes 7.9 times as long as C.
In (a) a bit in the header said that the fields are raw, and a failed test ended the program, instead of reporting an error.

| nbody | time | times C | if also expanded in the loop |
|---|--:|--:|--:|
| (e) test all fields that are read once, then compute with doubles; or else run the present code | 0.73 | 5.9 | 0.54 |
| (d) the compiler knows that the fields are flonums (as branch `field-types` does) | 0.63 | 5.1 | 0.44 |
| **(a) fields are stored as raw doubles** | **0.37** | **2.9** | **0.19** |
| the same without any tests | 0.32 | 2.6 | 0.16 |
| (b) reuse the box of a field | 1 | 7.9 | there are no boxes |

| (c) vectors of raw doubles | time | times C before | after |
|---|--:|--:|--:|
| matmul | 0.74 | 3.8 | 2.8 |
| spectral-norm | 1.02 | 3.1 | 3.1 |

spectral-norm calls a closure for each element, which probably hides everything else. "Expanded in the loop": the two procedures inline, and the
loops of `advance!` as C loops.

## Recommendation: a record type can say that fields are flonums

    (define-record body (flonum x y z vx vy vz mass))

The word `flonum` is optional: a record without it is what it is now, with the same C code. In such a field a flonum is stored
raw, and storing anything else is an error that names the setter. Nothing has to be proven, so it holds in every mode: for exported
records, with `tower -s`, in the REPL and with `eval`.

**Layout.** The raw fields come last, as an object with raw contents inside the record:

    [header][type][field]... [header: raw, n][double]...

- *Collector*: `scan` in heap.c steps over an object with raw contents wherever it meets its header. One line has to change: a
  large object is divided into ranges for several workers, and a range must not start among raw doubles. (The test of the whole heap
  with CHECK_HEAP has to learn it, too.)
- *Size*: one word more per record; no boxes, even for infinities and NaN.
- *Threads*: raw doubles are single words, so a reader sees the old value or the new one. As the type of a field never changes, no
  reader can take one for the other.
- *`eq?`*: reading a field makes the word again: the same one, except for values that need a box. There `eqv?` is needed, as for
  results of arithmetic.
- *Introspection*: `%record-ref` with an unknown type (printer, `,inspect`, `equal?`) asks the type which fields are raw. Code that
  knows the type does not ask.
- *Seed*: it can ignore the word `flonum`, but for the error.

With the same layout, a vector of flonums (c) is an object with raw contents, and few operations. It is worth it for matmul: 26%.

We expect some 150 lines for records and 100 for vectors. That is a guess, as is this: on a quiet machine, nbody would take
0.37 * 6.9 = 2.6 times as long as in C.

## Rejected

- **(a) without a word from the programmer**: raw if the first value is a flonum, and undone when something else is stored. Undoing is the
  problem. Another processor may have tested the record, and not yet read the field: it would take a tagged word for a double, or a
  double for a pointer. So all processors must stop, or each reader must look again. A record that starts with 0.0 and then gets a fixnum would do this
  each time, unless its type remembers. And each access where flonums are not certain needs code for both cases.
- **(e)** needs neither, but gains 27% only, for a second version of each such stretch of code.
- **(d) alone** gains 37%. Within a module it cannot be proven as things are: any file may use the full name `shapes#make-side`, exported or not.

## Open: programs that say nothing

nbody as it is written gains nothing. For a program or module that no other code can reach, the analysis of `field-types` could supply the word
`flonum` by itself; the code would then be the same as with it. It takes 200 lines, 12% more time for compiling the compiler, and a decision that full
names of what is not exported are out of reach. It can be added later, without changing anything above.
