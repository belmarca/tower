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

Tower dd0d705, Gambit 4.9.7-86, Chez 10.4.1; 25 December 2026. CPU seconds without the start, the least of 7 runs, by turns, `TOWER_CORES=1`;
memory at its peak, start included. Ratio: Tower to the faster of the other two.

| program | Tower s | Gambit s | Chez s | ratio | Tower MB | Gambit MB | Chez MB |
|---|--:|--:|--:|--:|--:|--:|--:|
| (start) | 0.00 | 0.01 | 0.07 | | 5 | 10 | 47 |
| diff | 0.60 | 0.40 | 0.28 | 2.14 | 39 | 28 | 47 |
| markdown | 0.58 | 0.88 | 0.42 | 1.40 | 49 | 69 | 83 |
| pratt | 0.73 | 1.18 | 0.52 | 1.39 | 11 | 22 | 47 |
| minilang | 0.69 | 0.83 | 0.51 | 1.36 | 11 | 24 | 47 |
| events | 0.47 | 0.50 | 0.36 | 1.32 | 38 | 50 | 47 |
| query | 0.61 | 0.73 | 0.47 | 1.31 | 29 | 28 | 47 |
| squeeze | 0.40 | 0.88 | 0.31 | 1.31 | 45 | 51 | 55 |
| kdtree | 0.46 | 0.37 | 0.37 | 1.25 | 29 | 24 | 47 |
| json | 0.46 | 0.90 | 0.41 | 1.12 | 43 | 83 | 67 |
| infer | 0.50 | 0.89 | 0.46 | 1.10 | 21 | 23 | 47 |
| rsa | 0.36 | 0.61 | 0.34 | 1.06 | 11 | 22 | 47 |
| sheet | 0.31 | 0.97 | 0.87 | 0.35 | 65 | 247 | 153 |

Geometric means: Tower needs 1.18 times the time of Chez and 0.69 times that of Gambit. Chez is faster in 11 of the 12 programs.

- The machine was not empty: a load of about 6 on 16 cores, from other compilers. The spread of the runs was not recorded.
- **The row of sheet is unfair to Gambit and Chez**, and so is the mean of 1.18 that leans on it: `support/lists.scm` gave them a
  `delete-duplicates` that copies the rest of the list for each element, which ours does not do. It is corrected, but the times above are from
  before; with it, Chez needed roughly a quarter less time and Gambit a tenth less (busy machine). To be measured again. Without sheet the mean
  against Chez is 1.31.
- The place of the code in memory alone can move a time by up to 20%, so ratios near 1.3 or below say little about one program. events, query
  and squeeze are such; that Chez is ahead in 11 of 12 is not in doubt because of it.
- Sizes were changed before this table, to come to about half a second or more; nothing was changed because of what Tower is good or bad at.
- SRFI 69 is mapped to each system's own hash tables, SRFI 1 to a few plain procedures where a system lacks them (`support/`).
