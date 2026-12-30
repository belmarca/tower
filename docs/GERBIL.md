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

Where the build calls Gambit's `gsc` to make machine code, a program that does nothing stands in for it: this test is about the compiler's own output. The library is next.

## How it works

`tests/gerbil/convert.py` puts the Scheme files into one program for Tower, and `gambit.sld` is a library with what they want from Gambit: some
570 names, whose interface is Gambit's and whose definitions are ours. A procedure of Gambit that we do not have says so when it is called.

At run time Gerbil's expander reads Scheme and evaluates it: transformers, and the 270 files of its core. This is Tower's own `eval`.
A compiled program that uses `eval` keeps its top level for that, see *eval* in docs/R7RS.md. Expanding and compiling 65 modules takes 80 s with
a Gerbil that gcc has not optimized (`OPT=-O0`, the default of the test, as this compiles in 35 s rather than two minutes).

## How fast (29 December)

Gerbil 0.19 compiles its own core, 65 modules to 500 files; without gcc, one after the other on a quiet machine:

| Gerbil's compiler, compiled by | elapsed | user |
|:--|--:|--:|
| Gambit, as Gerbil's build does it | 70.5 s | 37.4 s |
| Gambit, with a heap of at least 1.5 GB (`GAMBOPT=m1500000`), the best of three settings | 58.5 s | 32.9 s |
| Tower in the morning, `-O2` | 32.4 s | 31.4 s |
| Tower with the innermost binding of a parameter remembered (docs/LIBRARY.md, *Dynamic binding*) | 23.5 s | 22.6 s |
| ... and the collector's new policy (docs/RUNTIME.md), and the stand-in keeping hashes of symbols | 20.9 s | 20.5 s |
| ... and clauses for procedures with rest parameters (docs/PERFORMANCE.md) | 20.2 s | 19.8 s |

Gerbil reads its parameters 180 million times there, on average 35 bindings deep, and 93% of the time in the same state as the last time. The typed R7RS benchmarks of Gerbil
(git.cons.io/mighty-gerbils/gerbil-benchmarks), translated by its compiler: with Tower, all 19 take 0.76 of the time that they take with Gambit, by the geometric mean (30 December; from
`mbrotZ` 0.16 and `matrix` 0.59 to `deriv` 0.83 and `ctak` 0.96). Three are slower: `tak` 1.05, `wc` 1.15, which reads character by character, and `ray` 1.19, whose structures have fields
declared as flonums: the analysis of our compiler does not follow the procedures that make Gerbil's structures, so each number is still tested.

## The library and the tools (29 December)

Not yet a test in this repository; done by hand with the same stand-in:

- The Gerbil that Tower has built compiles Gerbil's whole library (`std/`), its language packages and its tools from their sources to Scheme, one after the other in
  255 s; the Gerbil that Gambit has built needs 392 s. The contents are the same.
- Tower makes machine code of 2,591 of the 2,596 files that this gives. One of the five others is still open: `std/parser/ebnf` and its stream want
  procedures of Gambit's reader (`macro-character-port-...`) that the stand-in does not have.
- 37 of the 38 modules with C code (`c-lambda`, `c-declare`: sockets, epoll, OpenSSL, zlib ...) compile. `convert.py` turns their C into `define-host` (docs/HOST.md).
  `std/debug/heap` looks into Gambit's own heap and has no meaning here.
- A running Gerbil can load such machine code: as an extension of a program, docs/EXTENSIONS.md.

Open: machine code for all modules with today's Gerbil, loaded by `gxi`, and the library's own tests compared with those on Gambit.

## The HTTP server (30 December)

`bench/gerbil-httpd/server.ss` is a small server on Gerbil's own `std/net/httpd`, unchanged: with its actors, its sockets, its JSON. The same source is built by Gambit (one program from all
modules, the faster of its two ways) and by Tower. Requests per second, medians of 3 rounds of 1.5 s, 64 connections, each answer compared byte for byte, no errors.
Gambit's threads use one core, so for several there are as many processes that share the port (`SO_REUSEPORT`); Tower is one process with as many processors.

| cores | page | Tower | Gambit | Gambit, 256 MB heap |
|--:|:--|--:|--:|--:|
| 1 | `/hello`, connection kept | 55,500 | 55,300 | **56,200** |
| 1 | `/hello`, a connection for each request | **25,400** | 23,200 | 24,900 |
| 1 | `/json`, 100 records | **5,470** | 4,770 | 5,410 |
| 1 | `/file`, 16 KB | **27,500** | 20,500 | 21,800 |
| 4 | `/hello`, connection kept | **175,000** | 174,100 | 172,000 |
| 4 | `/hello`, a connection for each request | **74,100** | 64,000 | 69,700 |
| 4 | `/json` | **17,700** | 13,600 | 16,500 |
| 4 | `/file` | **83,600** | 64,000 | 68,000 |
| 1 | memory | 94 MB | **33 MB** | 425 MB |
| 4 | memory | 148 MB | **80 MB** | 1,684 MB |

Differences of a few percent are within the spread of the rounds: with `/hello` on kept connections all three are the same. **The slowest answers are in places slower with Tower**, 99th percentile, against Gambit and Gambit
with the large heap: `/hello` on one core 3.1 ms against 2.1 and 1.4, `/json` on four 9.2 against 7.1 and 6.6, `/file` on four 2.5 against 2.5 and 1.4; `/hello` on four 1.1 against 1.4 and 0.6. Part of it was the collector, which
stops all processors at once: when it no longer read all constants each time (docs/RUNTIME.md; with some smaller changes to the stand-in), 4.4 ms became 3.1 for `/hello` on one core, and 5.9 became 4.3 for `/file`.
With 16 processors and 200 connections, 800,000 answers in three mixes of pages were right to the last byte.

Clients and server were on one machine of 8 cores, on different ones. Its clock is slow (`hpet`: some 0.8 µs for each reading, one at a time for all cores), and Gerbil's server reads it three times for each request, with both systems.
Gambit's build as one program stops, as two modules of Gerbil define the same C function, `ffi_print_float`: the second, identical one was removed from the generated C, and the build finished by hand.

`TOWER_CORES` says how many processors: 1 is the default in programs from Gerbil. Its runtime and library are mostly ready for several (they lock with `##vector-cas!`), but `create-directory*` for instance is not.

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
- The fields of Gambit's own structures, threads and ports for instance, are copied into what Gerbil's compiler writes.
