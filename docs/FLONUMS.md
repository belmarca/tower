# Flonums in records and vectors

A flonum that is a value has a tag. To compute with it, we test the tag and turn the word into a double, and back at the end. (There are few boxes: our
flonums are self-tagged, `runtime/c/word.h`, so 0.0 and magnitudes from 2^-255 to 2^257 are in the word itself.) In nbody that was most of the work.
Two kinds of objects hold raw doubles instead.

## Records: nothing to say

    (define-record-type body (make-body x y z name) body? (x body-x set-body-x!) ...)

If the program stores nothing but flonums in the field `x` of any `body`, all of them have a raw double there. src/places.scm finds that out, see
[TYPES.md](TYPES.md); the programmer says nothing, and sees no difference. If a single store may be something else, the field is an ordinary one.

**Layout.** The raw fields come last, as an object with raw contents inside the record:

    [header][type][name] [header: 17, n][x][y][z]

- *Collector*: it steps over an object with raw contents wherever it meets its header, so nothing had to change. (Only objects of more than 8192
  words are divided without looking at them; a type with 4000 fields or more has no raw ones.)
- *Threads*: a raw double is one word, so a reader sees the old value or the new one. The layout of a type never changes while the program runs.
- *The descriptor* tells where things are: in its list of names, `x` is `(x . 4)`, the fourth word of the record. `%record-fields` gives names and values for
  a record of any type: `write` and `describe` use it.
- *All code of the program must know the type* where it reads or changes a raw field, since a word there is no value. If some code does not, no type of the program has raw
  fields. Code of the library reads others with `%record-word`. It changes mutexes, threads
  and so on with `%record-word-cas!`, often where their type is not known. Both are promises of the library, and nothing proves them.
- *Reading* makes the word again, with a new box for a magnitude that needs one: then `eqv?` holds, and not `eq?`, as for results of arithmetic.
- *Size*: a word more for each record; no boxes.

A type that a module defines has no raw fields, as others may store anything there; nor has any in the REPL, `tower debug`, `tower record` and `tower explore`.

## Vectors: (srfi 160 f64)

An ordinary vector stays what it is: any element can be anything, and `vector-set!` in one place would change the type for all vectors that
could be there. SRFI 160 has a type for it: `f64vector`, an object of kind 20 with raw doubles. `f64vector-ref` and `f64vector-set!` are primitives, checked
like those of vectors, and what improve.scm knows of an index holds for them, too. To store anything but a flonum is an error. The other procedures
are in `lib/srfi/160/f64.sld`. In the core the primitives have the same names.

Gambit, too, has both: its `f64vector`, and fields of structures that are declared to be flonums (`lib/_std.scm`, `gsc/_t-c-2.scm`; we read
them, and copied nothing). What differs is that nobody has to declare anything for records here.

## Doubles before a loop

A parameter, a captured variable or a result is a word also if places.scm knows that it is a flonum. If a loop without calls computes with
it, it becomes a double before the loop: `doubles-before-loops` in src/improve.scm.

## What it gains

Millions of instructions (`tools/count-blocks`), the program and the library without the runtime in C. The first four are core programs of bench/, unchanged;
the vectors are R7RS programs of our own, once with `vector` and once with `f64vector`:

| | main, before | now | what helps |
|---|--:|--:|---|
| nbody, 100000 steps | 591 | 161 | raw fields |
| matmul 200 | 328 | 271 | doubles before loops |
| mandelbrot 400 | 405 | 284 | doubles before loops |
| spectral-norm 200 | 89 | 57 | doubles before loops |
| kdtree of bench/real | 2169 | 1932 | types of places |

| | `vector`, before | `vector`, now | `f64vector` |
|---|--:|--:|--:|
| product of matrices, 200 | 403 | 323 | 194 |
| fft, 65536 points, 4 times | 723 | 718 | 552 |

A step of nbody takes about 1609 instructions, and 556 in C.

Time relative to C (gcc -O2), least of 7 runs by turns, on a machine that others used, too: nbody 7.0 before and 1.8 now, mandelbrot 1.07 and 1.03,
matmul 2.7 and 2.4, spectral-norm 2.1 and 1.4.

## Measured by hand before

A step of nbody took 6234 instructions, and 556 in C:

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

Hand-changed C for `attract!` and `move!`; time relative to the code of then, median of 15 rounds in random order, on a busy machine:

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

## Rejected

- **A word from the programmer**, `(define-record body (flonum x y z))`, as the branch `raw-fields` had it: R7RS has no place for it in `define-record-type`, and
  programs that do not say it gain nothing.
- **Raw if the first value is a flonum**, and undone when something else is stored. Undoing is the
  problem. Another processor may have tested the record, and not yet read the field: it would take a tagged word for a double, or a
  double for a pointer. So all processors must stop, or each reader must look again. A record that starts with 0.0 and then gets a fixnum would do this
  each time, unless its type remembers. And each access where flonums are not certain needs code for both cases.
- **(e)** needs neither, but gains 27% only, for a second version of each such stretch of code.
