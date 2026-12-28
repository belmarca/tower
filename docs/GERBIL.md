# Gerbil on Tower

[Gerbil](https://cons.io) is a language on top of Gambit: its runtime, its expander and its compiler `gxc` are written in Gerbil, and
`gxc` writes Scheme for Gambit. Here Tower takes the place of Gambit, and Gerbil 0.19 is not changed. Two tests do this:

| | |
|:--|:--|
| `make check-gerbil-bootstrap` | Gerbil builds itself, on Tower, to a fixed point. No Gambit is needed. (`tests/gerbil/bootstrap.sh`) |
| `make check-gerbil` | five programs in Gerbil, translated by a `gxc` that Gambit has made, and compiled by Tower: the same results. (`tests/gerbil/run.sh`) |

## The bootstrap

    git clone https://github.com/belmarca/tower && cd tower && make
    git clone --branch v0.19 https://github.com/mighty-gerbils/gerbil ../gerbil
    make check-gerbil-bootstrap GERBIL=../gerbil

It wants what Tower wants (Linux on x86-64 and gcc 15 or later: *Requirements* in README.md), Python 3.11, 3 GB of memory and some five minutes. Gerbil's directory is only
read. `tests/gerbil/bootstrap.sh directory` keeps all that it makes in this directory.

A compiler written in its own language needs an earlier version of itself. Gerbil brings one along, as Scheme: `src/bootstrap/`.

1. Tower compiles this Scheme: **the first Gerbil**.
2. The first Gerbil runs the first stage of Gerbil's own build: its scripts `src/build/build-builtin-ssxi.ss` and `src/build/build1.ss`, as they are.
   They compile the 65 modules of runtime, expander and compiler from their sources, to 500 files: **the first output**.
3. Tower compiles the first output: **the second Gerbil**. It does the same again, and finds only the first output, nothing that came with Gerbil.
   **The second output is the first one, byte for byte.**

If Gambit has built Gerbil in the same directory (`./configure && make`), then step 2 also compares: Gambit's build leaves the same 500 files. They contain
the same data. (Not the same bytes: line breaks differ, and so do some numbers in generated names, presumably since Gambit evaluates arguments in another order.
`tests/gerbil/same.py` demands that these names correspond one to one.) Without this comparison one would only know that Tower's Gerbil agrees with itself.

Where the build calls Gambit's `gsc` to make machine code, `true` stands in for it.
With `ENGINE=node` the first Gerbil also runs as WebAssembly ([BACKENDS.md](BACKENDS.md)), and must make the same files there.

## The library

With `STD=1` the second Gerbil also compiles Gerbil's library, `std/`: the 578 modules that its `build-spec.ss` names, to 3853 files, 3271 of them in `lib/std`.
With `ENGINE=node` the Gerbil in WebAssembly does the same, and must make the same files. Modules are compiled in the order of their dependencies
(`tests/gerbil/order.py`), 50 in a process: a Gerbil that has compiled all of them holds more than the 4 GB that WebAssembly can address.

    make check-gerbil-bootstrap GERBIL=../gerbil STD=1 ENGINE=node

Gambit's build of the same sources has the same data in these files, if each module is compiled in a process of its own:

    python3 -I tests/gerbil/same.py -common -tables ../gerbil/build/lib/std directory/lib/std

This is not part of the test. In one process, what Gerbil has loaded for one module changes how it optimizes the next: with more known about a procedure, a
check disappears. `-tables` ignores the order in which the contents of tables are written, which depends on the numbers in generated names.

This is compiling, to Scheme. Many of these modules contain C (`c-declare`, `c-lambda`), which Tower does not compile yet, so programs cannot use them.
Gerbil's tools are not part of this either, nor is loading machine code into a running Gerbil.

## How it works

`tests/gerbil/convert.py` puts the Scheme files into one program for Tower, and `gambit.sld` is a library with what they want from Gambit: some
740 names, whose interface is Gambit's and whose definitions are ours. A procedure of Gambit that we do not have says so when it is called.

At run time Gerbil's expander reads Scheme and evaluates it: transformers, and the 270 files of its core. This is Tower's own `eval`.
A compiled program that uses `eval` keeps its top level for that, see *eval* in docs/R7RS.md. Expanding and compiling 65 modules takes 80 s with
a Gerbil that gcc has not optimized (`OPT=-O0`, the default of the test, as this compiles in 35 s rather than two minutes).

## What it found

In Tower:

- `eval` in a compiled program did not see the program, loaded libraries a second time, and silently changed variables that the compiler had taken as constant.
- A program with C code (`define-host`) was one file for gcc, whatever its size: 145 MB here. Large ones are now divided (docs/HOST.md).
- gcc keeps the expansion of each macro, for its messages: 40% of its memory with our tables. `-ftrack-macro-expansion=0`.
- `%element` says that its operand is a vector. There was no way to write a word of any record without saying anything about it: `%set-record-word!`.
- The C is too long: 24 times as long as the Scheme. Next (docs/ROADMAP.md).

In our stand-in for Gambit, the instructive ones:

- **The hash of a symbol is part of Gambit's interface.** Gerbil's `case` makes tables from it when it compiles, so they are only right if they are used with
  the same hash: FNV-1a of the characters.
- A module is known by its path. `path-normalize` has to give one path to each file; else `mop.ss` is loaded six times, with six different types `:port`.
- `equal?` compares structures by their fields, and has to end on circular ones, as types of Gerbil are.
- `(read-line port #f)` reads all that is left. Ours took no notice of the `#f`: C files that Gerbil includes were cut off after their first line, and nothing said so.
  Only the comparison with Gambit found it.
- `#lang` is not a symbol. Gerbil finds out that a file begins with it because Gambit's reader fails there, at position 0.
- The fields of Gambit's own structures, threads and ports for instance, are copied into what Gerbil's compiler writes.
