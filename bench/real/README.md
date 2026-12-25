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
| infer | infers types after Hindley and Milner, for 40 000 random terms | records that change, `assq`, `raise` |
| sheet | a spreadsheet: formulas are parsed and calculated when needed | hash table with strings, `string-append`, `append-map` |
| pratt | tokenizer, parser, simplifier, pretty-printer, compiler to closures | records, closures, lists as stacks |
| events | simulates an emergency room with an event queue | a heap in a vector, closures as events, flonums in records |
| squeeze | LZ77 and Huffman codes, packs and unpacks 800 000 bytes | bytevectors, `quotient` and `remainder` |
| diff | the algorithm of Myers, writes and applies patches, compares words | vectors of integers, strings, a hash table |
| kdtree | nearest places, balls, boxes and clusters in a k-d tree | flonums in vectors, `let-values`, sorting of lists |
| query | queries like SQL, compiled to closures, over lists of records | closures called through lists, `equal?` hash tables, rationals |
| rsa | primes, keys, encryption, two attacks | large exact integers |

## The systems

- **Gambit** gets `support/gambit.scm` and `support/lists.scm` in place of the imports, with the declarations of ecraven's
  r7rs-benchmarks (`standard-bindings`, `extended-bindings`, `block`; safe). SRFI 69 is mapped to Gambit's own tables.
  `let-values`, `let*-values` and `define-values` are macros on `receive` there, because 4.9.7-86 compiles its own ones wrongly.
- **Chez** compiles the whole program at `optimize-level` 2 with the libraries in `support/chez`; SRFI 69 is mapped to its own hash tables.
- `support/lists.scm` has the procedures of SRFI 1 that they lack.
- Names that Gambit has, too (`random-real`, `integer-length`), are avoided: with these declarations it would use its own.

What R7RS leaves open must not show: the order in which `map` and arguments are evaluated, the order of a hash table, how a flonum is
written, whether `(/ 0 1.5)` is exact. The programs do not depend on it, so all systems print what is in `expected/`.
