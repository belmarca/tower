# Real programs

Twelve programs of 190 to 360 lines, written in plain R7RS with SRFI 1, 69 and 132 as one would write them for any Scheme:
records, closures, strings and string ports, association lists, hash tables, `guard`, exact integers and flonums mixed. They
were written before their author looked at how our compiler works, and they are **not to be changed to make them faster**, nor
is the compiler to be tuned for one of them: they show where we are slow when nobody has looked. An error in a program is
corrected for all systems.

    bench/real/run.py                                   run all with Tower, check what they print
    bench/real/run.py --small --system tower,gambit     small inputs, the systems compared with each other: a test
    bench/real/run.py --system tower,gambit,chez --runs 7 --compare      the table below
    bench/real/run.py --system count                    instructions, for a busy machine

| program | what it does | what it uses most |
|---|---|---|
| json | writes and reads a document of 880 000 characters, compares, changes and queries it | string ports, one character at a time; association lists |
| markdown | converts Markdown to HTML, blocks and then the text in them | `substring`, `string-ref`, string ports, lists of lines |
| minilang | interprets a small language with closures, `return` and `break` | `case` on symbols, `assq`, `call/cc`, `guard`, `map` |
| infer | infers types after Hindley and Milner, for 150 000 random terms | records that change, `assq`, `raise` |
| sheet | a spreadsheet: formulas are parsed and calculated when needed | hash table with strings, `string-append`, `append-map` |
| pratt | tokenizer, parser, simplifier, pretty-printer, compiler to closures | records, closures, lists as stacks |
| events | simulates an emergency room with an event queue | a heap in a vector, closures as events, flonums in records |
| squeeze | LZ77 and Huffman codes, packs and unpacks about 1 400 000 bytes | bytevectors, `quotient` and `remainder` |
| diff | the algorithm of Myers, writes and applies patches, compares words | vectors of integers, strings, a hash table |
| kdtree | nearest places, balls, boxes and clusters in a k-d tree | flonums in vectors, `let-values`, sorting of lists |
| query | queries like SQL, compiled to closures, over lists of records | closures called through lists, `equal?` hash tables, rationals |
| rsa | primes, keys, encryption, two attacks | large exact integers |

## The systems

- **Gambit** gets `support/gambit.scm` and `support/lists.scm` in place of the imports, with the declarations of ecraven's
  r7rs-benchmarks (`standard-bindings`, `extended-bindings`, `block`; safe). SRFI 69 is mapped to Gambit's own tables.
  `let-values`, `let*-values` and `define-values` are macros on `receive` there, because 4.9.7-86 compiles its own ones wrongly.
- **Chez** compiles the whole program at `optimize-level` 2 with the libraries in `support/chez`; SRFI 69 is mapped to its own hash tables.
- `support/lists.scm` has the procedures of SRFI 1 that they lack; what Gambit has built in, it takes from there. They are the same loops as ours,
  with two differences: ours also test how a list ends, and with two lists our `fold` and `every` go through `apply`, those there do not. The
  latter weighs less than 0.2% of the instructions of diff and pratt, the only programs that use it.
- Names that Gambit has, too (`random-real`, `integer-length`), are avoided: with these declarations it would use its own.

What R7RS leaves open must not show: the order in which `map` and arguments are evaluated, the order of a hash table, how a flonum is
written, whether `(/ 0 1.5)` is exact. `expected/` was made from a run in which all three systems printed the same.

## Results

Tower a588501, Gambit 4.9.7-86, Chez 10.4.1; 25 December 2026, 15:12, nothing else at work. CPU seconds without the start, the least of 5 runs, by turns, `TOWER_CORES=1`;
memory at its peak, start included. Ratio: Tower to the faster of the other two.

| program | Tower s | Gambit s | Chez s | ratio | Tower MB | Gambit MB | Chez MB |
|---|--:|--:|--:|--:|--:|--:|--:|
| (start) | 0.00 | 0.01 | 0.05 | | 4 | 10 | 47 |
| diff | 0.24 | 0.29 | 0.21 | 1.15 | 29 | 28 | 47 |
| rsa | 0.27 | 0.45 | 0.25 | 1.06 | 11 | 22 | 47 |
| markdown | 0.28 | 0.70 | 0.32 | 0.88 | 28 | 69 | 83 |
| pratt | 0.34 | 0.86 | 0.38 | 0.88 | 11 | 22 | 47 |
| events | 0.20 | 0.36 | 0.24 | 0.86 | 33 | 50 | 47 |
| minilang | 0.32 | 0.59 | 0.38 | 0.84 | 11 | 24 | 47 |
| squeeze | 0.18 | 0.68 | 0.22 | 0.79 | 49 | 52 | 55 |
| json | 0.21 | 0.65 | 0.28 | 0.76 | 49 | 83 | 62 |
| query | 0.25 | 0.53 | 0.33 | 0.76 | 23 | 28 | 47 |
| infer | 0.25 | 0.63 | 0.34 | 0.75 | 20 | 23 | 47 |
| kdtree | 0.20 | 0.29 | 0.27 | 0.73 | 23 | 24 | 47 |
| sheet | 0.14 | 0.61 | 0.34 | 0.41 | 83 | 105 | 59 |

Geometric means: Tower needs 0.80 times the time of Chez, 0.44 times that of Gambit, and 0.80 times that of the faster of the two (0.85 without sheet). Chez is ahead in diff and rsa.

- We have looked at where these programs spend their time, and improved the library and the compiler by it (short strings, ports, string tables, inlining). No program was changed for it, and nothing recognizes them;
  but they are no longer programs that nobody has looked at.
- The place of the code in memory alone can move a time by up to 20%, so ratios near 1 say little about one program.
- Sizes were changed once, before the first table, to come to about half a second or more on a busy machine; nothing was changed because of what Tower is good or bad at.
- SRFI 69 is mapped to each system's own hash tables, SRFI 1 to a few plain procedures where a system lacks them (`support/`).
