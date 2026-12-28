# Values and memory layout

Every value is one 64-bit word. This is the layout of the C target, the only one today
(see [BACKENDS.md](BACKENDS.md)), and of the seed. Both take it from `runtime/c/word.h`.

## Tags

Heap objects are 8-byte aligned, so the low 3 bits are free for a tag.

| low 3 bits  | meaning  | payload |
|-------------|----------|---------|
| `000`       | fixnum   | signed 61-bit integer, shifted left 3 |
| `001`       | pair     | address of `[car][cdr]` (no header) |
| `010`       | object   | address of `[header][field]...` |
| `011` `110` `111` | flonum | an IEEE double, *in the word itself* |
| `100`       | code     | a code address (closure entry, or return address) |
| `101`       | constant | `()`, `#f`, characters, headers... |

### Constants (`101`)

| low byte | meaning |
|----------|---------|
| `0x05` `#f` ; `0x15` `#t` ; `0x25` `()` ; `0x35` void ; `0x45` eof ; `0x55` unbound ; `0x65` moved (GC only; the C runtime puts an address in the bits above) | whole word |
| `0x95` | the cdr of a pair that is still to be filled: `count << 16 \| processor << 8 \| 0x95` (src/forwards.scm). No program ever sees one: what is returned has no such pair |
| `0x85` | character: `code point << 8 \| 0x85` |
| `0x0D` | object header (never a first-class value) |

### Object headers

    63                          16 15       8 7        0
    +-----------------------------+----------+----------+
    |            count            |   kind   |   0x0D   |
    +-----------------------------+----------+----------+

`count` is the number of field words, except for strings where it is the number
of **bytes**. Kinds are < 32, so `header >> 13` is exactly the *tagged fixnum*
`count`: bounds checks need no untagging.

| kind | object | fields |
|------|--------|--------|
| 1 | closure | `[code][free variable]...`, and how many arguments it takes, see below |
| 2 | vector | elements |
| 3 | record | `[type descriptor][field]...`, and after them perhaps `[header: 17, n][raw double]...` (FLONUMS.md) |
| 4 | symbol | `[value][name string][hash fixnum]` |
| 5 | continuation | `[dynamic state][stack word]...` |
| 6 | cell | `[value]`, for captured variables that are assigned |
| 7 | ratio | `[numerator][denominator]`, exact integers (NUMBERS.md) |
| 16 | string | raw bytes, padded to 8 (kinds >= 16 hold raw data: the GC does not look inside) |
| 17 | flonum | one raw double (only for doubles that do not fit in a word) |
| 18, 19 | integer that is no fixnum, positive or negative | digits of the absolute value in base 2^60, as fixnums, least significant first |
| 20 | f64vector | raw doubles (FLONUMS.md) |
| 21 | complex number | `[real part][imaginary part]`, raw doubles, if both are flonums (COMPLEX.md); any others are records |

### Closures say how many arguments they take

The kind byte of a closure has three free bits at the top: n + 1 if its code takes exactly n arguments, 0 to 6; 0 if the code looks at
`vm.argc` itself (rest parameters, more than 6). So one comparison of one byte tests that a procedure is called, and with the right
number of arguments (`TAKES` in `runtime/c/word.h`), and only calls that fail it store the number: DIRECT.md. All that reads a kind masks these bits.

The code is an address without a tag; it is aligned to 16 bytes, so for the collector it is a fixnum. A `case-lambda` is a constant
`[code for n arguments][clauses][code for any other number]`, where `clauses` is a constant that can be no free variable, and n is that of the clause for the usual calls. If it captures variables, they come after these words.

### Flonums in the word ("float self-tagging")

After Melancon, Serrano and Feeley, *Float Self-Tagging* (2025). The three top
exponent bits of nearly every double in practice are `011`, `100` or `000`. We
rotate the word left by 4 and add 3, so that they *become* the tag:

    encode:  w = rotl(bits, 4) + 3             valid if (w & 7) is 3, 6 or 7
    decode:  bits = rotr(w - 3, 4)

Zero, and magnitudes in 2^-255 .. 2^257, need no allocation. Everything else
(including infinities and NaN) is boxed as kind 17. Test for the tag without
masking: bit `(w & 31)` of `0xC8C8C8C8`.

## Invariants

1. **Registers, stack slots and object fields always hold tagged words.**
   Exception: raw doubles may live in machine registers between calls, but are
   encoded before being pushed on the stack.
2. **An 8-aligned address *is* a fixnum** (its low bits are `000`), counting in
   words. Low-level code, including the GC, manipulates addresses without
   breaking rule 1: adding fixnum 1 moves one word forward.
3. **On the stack, tag `100` always marks a return address.** The stack can be
   cut into frames, and scanned precisely by the GC, with no stack maps.
4. Each processor (OS thread) allocates in its own region, shared by heap and stack: the heap grows up, the
   stack grows down, and no lock is ever needed to allocate.

      lo                                                         hi
      +------------------+----------- - - ----------+------------+
      | heap ---->    hp |          free            | sp <-- stack |
      +------------------+----------- - - ----------+------------+

   One test, `sp - hp < processor->reserve`, detects heap exhaustion *and*
   stack overflow. To interrupt a processor (to switch green threads, or to
   stop the world for a GC) another one sets its `reserve` to a huge value: the same test fails.
5. A stack that is captured (`call/cc`, thread switch, region full) moves to the heap as a continuation
   object, and an *underflow frame* is left at the bottom of the now empty stack. Returning into it brings back
   a few frames at a time. So switching threads costs only the frames pushed since the last switch, whatever the depth.
