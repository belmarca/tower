# What would make our programs faster?

A study, December 2026. Nothing here is built. "Measured" means counted for this page, on our generated C; what is from a paper or from other sources
has a number in brackets; what is neither is called a guess. The machine was busy (load 20 to 30), so we counted instructions and did not take times.

## 1. Type checks: remove them ahead of time, at run time, or with a profile?

**What is there to gain?** We took the C of programs from ecraven's collection and told gcc, with `__builtin_unreachable()`, that some things never
happen. Then the tests for them disappear, with all that they keep gcc from doing. Instructions of the program's own code, relative to now:

| | no test ever fails | and no slow arithmetic that this run did not need | and no branch that this run did not take | gcc's own profile feedback | own code, of all instructions |
|---|--:|--:|--:|--:|--:|
| nqueens | 0.94 | 0.81 | 0.56 | 0.95 | 100% |
| earley | 0.90 | 0.86 | 0.84 | 1.00 | 75% |
| maze | 0.90 | 0.80 | 0.71 | 1.00 | 91% |
| nucleic | 0.81 | 0.80 | 0.67 | 1.04 | 66% |
| conform | 0.80 | 0.80 | 0.77 | 1.01 | 98% |
| browse | 0.85 | 0.85 | 0.82 | 0.99 | 57% |
| quicksort | 0.83 | 0.73 | 0.70 | 0.99 | 96% |

- The first two columns are the most that *any* removal of tests and slow paths can give: 6 to 27% of the instructions of a program's own code. The third is
  a bound for profiles and JIT compilers that inline nothing new: it needs a perfect prediction and guards that cost nothing, and it also drops branches
  of the program itself that were not taken.
- **Time will gain less than instructions**, as processors predict these tests well. That is the experience of all who measured both (table below). Our own
  times of these variants are missing: it is the first thing to do on a quiet machine.
- Branch `facts` counted the tests executed by bench/ (core language): 35% repeat what is known in the same procedure (13% surely; the rest are the same value under
  another name), 25% are about overflow and indices, 16% follow from types across the whole program, 5% only from the types of the input, 4% are between these two, 0.4%
  see several types, 16% are for space and interrupts. **So only 5 to 9% need the run itself.** ecraven's programs are being counted.

### The three ways

| | ahead of time, by analysis | at run time, from profiles (JIT) | ahead of time, with the profile of an earlier run |
|---|---|---|---|
| knows, and the others do not | what holds in *all* runs. So no guard is left, tests can move out of loops, and representations can change (raw doubles, no closure). Has time to think | types of this input; which procedure a variable holds; present values of globals; code of other modules and of `eval` | the same as a JIT, but about yesterday; and has time to think |
| cannot know | types of input; targets of most unknown calls; how often | anything for certain: a guard or a way back stays | this input: guards *and* the general version stay |
| checks removed, reported | static BBV with 2 versions: 54% and 62% (Bigloo, Gambit) [1]; type recovery in Chez: 60% [2] | lazy BBV, JavaScript: 71% [3]; across calls: 94% [4] | found none for a Scheme |
| time gained, reported | **about 10%** [1], with 2 versions as with 20 | 21% [3], and 14.5% more across calls [4], over a simple JIT without types whose tests cost more. Hopc, changing inline caches in the running machine code: fewer reads, **0% time** [5] | gcc's own feedback on our C, measured above: -5% to +4% instructions |
| code | with 2 versions about the same, in Bigloo smaller; with 20 up to 10 times [1] | only what runs: +0.2% [3], +2.2% [4] | larger where it is hot (measured: not) |
| compile time | up to 1.5 times with 2 versions, 22 times with 20 [1] | at run time: 1% more than that JIT took before [4]; Pycket spent less than 10%, in some programs more than 50% of the run compiling [6] | two builds and a run |
| compiler, lines | Bigloo: 8327, 746 of them for debugging [7]; Chez's type recovery: 2534, and 1547 for the lattice [8]; ours now: 540 in improve.scm for everything | Gambit's own code generator for x86-64: 8400 [9]; and profiles, guards and ways back on top | collecting and reading profiles, some 200, and guards: a guess |
| warm-up, memory | none | seconds in the worst case; the compiler (ours: 7.3 MB) in every executable | none |
| separate compilation | sees one module and the interfaces it uses | sees everything | one profile for each module |
| readable C | yes, there are two versions of some loops | no C at all | yes |
| same input, same bytes | yes | the executable yes, the code that runs no | yes, if the profile counts as input and is kept with the source |
| threads | nothing to do | code must be published to, and withdrawn from, processors that run it | nothing to do |
| debugger, backtraces | as now | must describe code that did not exist when the program was built, and go back to the general code in the middle of a procedure | as now |
| replay | as now | logs count space tests (`COUNTED` in vm.h), so either all versions make the same tests, or the log says when code was exchanged | as now |

Two more observations:

- **We already bet, without a JIT.** Direct functions ([DIRECT.md](DIRECT.md)) assume fixnums, have a way back to the general code in the middle of a computation, and stop betting
  for 1000 calls after they lost. And the split for flonums ([FLONUM-LOOPS.md](FLONUM-LOOPS.md), change 3) *is* basic block versioning with two versions, for one
  type and only at joins. "Numbers are most often fixnums" is right so often that a profile has little to add.
- **The leaders of ecraven's table use neither.** In his results the geometric means relative to Gambit are Chez 0.81, Loko 1.22, Bigloo 1.34 [10]. Chez
  has type recovery inside procedures; Bigloo has static BBV, but its switch is off by default [7]. Guile, which has a JIT (without profiles: from memory), takes 2.06.

### What I would do, and what would change my mind

**Ahead of time, in three steps, and stop when a step gives less than 3% of the instructions of ecraven's programs:**

1. What `facts` does: facts inside a procedure, with ranges, that a slow call does not destroy. This is needed whatever comes later.
2. *Two versions* of a join or loop where the facts that arrive differ and the code after it tests them: `worth-splitting?` in improve.scm, for all types and not
   only flonums, under the same budget. This is static BBV with a limit of 2 for the part of it that we lack, some 100 lines (a guess), not 8000.
3. *Types of parameters and results* of procedures that are never used as values: all their calls are known in a module. The join over all calls,
   as branch `field-types` does it for a whole program.

No profile format of our own, and no JIT. I would change my mind if

- in ecraven's programs more than 20% of the tests depend on the input only (bench/: 5 to 9%), *and* on a quiet machine the third column above gives more
  than 10% *time* over the second, after steps 1 to 3;
- or inlining a procedure that is known only at run time gives more than 20% in several programs, tried by hand in the C. conform makes an unknown
  call every 72 instructions and quicksort every 119, the other five less than one in 3000. Even then I would first try the third way: a profile that names the targets, and one guarded copy;
- or programs that `eval` much, or live in the REPL, become important. There, gcc's fraction of a second is what hurts, and not the checks.

## 2. Stalin

A closed world: the whole program, no `eval`, no REPL, no separate compilation, and it was never meant to be a tool for development. It says of itself that it is often several times faster than
Scheme->C, Gambit, Bigloo and Chez of 1999, "much of this" due to analysis of the whole program and closure conversion [11]. In ecraven's table, on the 33
programs that it could run, it takes 1.39 times Gambit's time and 1.52 times Chez's, but is the first in 8, most of them with flonums (fibfp, mbrot, pnpoly, simplex) or `call/cc` (ctak, fibc) [10]. (We do not know with what
options.) "Hello world" took somebody 5 s to compile [12].

| what it does | what it gives | does it fit us? | the smallest version for our passes |
|---|---|---|---|
| Flow analysis: for each expression the set of its types and procedures | the base of all that follows | per module only; `set!` from the REPL and `,compile` must be able to break it | a join over all calls for procedures that never escape: step 3 above |
| Representation by type set: no tag where there is one type | raw doubles in records and vectors | the debugger and the collector rely on tagged words | exists: branches `raw-fields` (declared) and `field-types` (inferred): nbody 39% less time, 14 of 16 programs the same |
| Closures that disappear | "in half of the benchmarks" all of them, with all indirections [11] | yes | **we have it.** lower.scm makes each local procedure a jump, a lifted procedure, or a closure as the last choice. Measured in nine programs: their own code makes at most one closure in 5900 instructions |
| Variables that become global when only one instance can exist | nothing to pass and save | no: two threads can run the same procedure | one pointer to a block of the variables that never change, instead of each as a parameter: earley saves 10 words in each frame (the others 2 to 5); its main procedure hands 6 of its 9 parameters on unchanged. Only worthwhile if more programs look like this |
| Allocation on the stack or in regions, by lifetime | no collector | stacks are captured in constant time, so nothing may point into them | nothing. The collector takes 1% of cat, equal, parsing and ray; where it takes much (earley, 57% of the time) the objects do live long |
| Direct style, except where `call/cc` needs more | cheap calls | our stack makes `call/cc` cheap for everybody | direct functions: built |

So of Stalin we lack the flow of *types* between procedures, and little else.

## 3. Chez, Gambit, Bigloo

| | what it gives | us |
|---|---|---|
| **cp0** (Chez): inlines if what is *left after folding* is small, not if the procedure is; 5880 lines, mostly folding of primitives [8] | not measured alone | `small?` looks at the size before. A procedure that is large, but small for a constant argument, is not inlined, except when that argument is a procedure (`worth-specializing?`). Smallest version: try, measure, and take it back, under the same budget; 60 lines (a guess) |
| **Type recovery** (Chez, `cptypes`) | 60% of checks [2] | step 1 above; it also stays inside a procedure |
| **Closure optimization** (Keep, Hearn, Dybvig) | 57% of closures, 58% of their allocation; time **3.6%** on average, from 0 to 20% [13] | nearly nothing left to gain: see "closures that disappear" |
| **Registers saved once** (Chez: lazily, and kept in the frame over several calls: from memory) | | we pop a frame at each return, and save again at the next call. Measured: 26 to 54% of the words saved were in the frame just popped. Keeping them there would save 0.6 to 4.7% of the instructions (nqueens 0.6, nucleic 1.0, earley 2.8, maze 4.7), at the price of frames that several segments share. Not now |
| **Segmented stack**, `call/cc` in constant time | | we have the same, by other means |
| **Collector with generations** (Chez) | | branch `generations`, 160 lines: programs that spend their time collecting take 5 to 30% less. See section 5 |
| **Library written by hand** (all three; Gambit partly in C) | | **our largest gap**, see section 5 |
| **Flow analysis** (Bigloo, `Cfa`: 7717 lines [7]) | direct calls, no tags inside | step 3 above has the useful half |
| **Static BBV** | about 10% [1] | steps 1 and 2 |

## 4. If there were to be a JIT compiler

**Large parts exist.** `,compile` makes native code of the running program with gcc, and branch `adaptive` does so in the background. Each point where a space test can fail is a point where code
can be exchanged: all live values are in a tagged frame, whose layout the debugger knows. Direct functions show how to leave fast code in the middle.

**What is missing:** counters and types at calls and joins; guards; a table of what depends on which assumption, and stopping all processors to
withdraw code; descriptions for backtraces; and a code generator that takes milliseconds.

| code generator | size | speed of its code |
|---|---|---|
| gcc, as now | 0 | the best, after 0.2 to 1 s |
| templates that gcc compiles from our macros, copied and filled in ("copy and patch") | one template for each operation and place of its operands: 1666 for WebAssembly [14]. Our segments have the form that this needs: all in registers, tail calls, `preserve_none`. 600 to 1000 lines, a guess | 14% faster than clang -O0, 22 to 25% slower than -O1 to -O3 [14]: *slower than what we have ahead of time*, unless guards and inlining win more than that |
| our own assembler for x86-64 | Gambit's: 8400 lines [9] | between the two |

CPython took the second way: after three releases it is 4 to 12% faster than its *interpreter*, and the proposal to make it a supported part was withdrawn [15].

**For simplicity** it is the worst of all steps: a second implementation of each IR operation, that must have the same errors, space tests and frames; machine code that nobody can read; and a
program whose speed depends on its history. **Recommendation: none.** If the REPL needs faster compilation one day, templates are the way, *without* profiles: that is a back end, not a JIT compiler.

## 5. Where the time goes in ecraven's programs

To come.

## 6. The list

To come.

## Sources

1. Melançon, Feeley, Serrano: Static Basic Block Versioning, ECOOP 2024. drops.dagstuhl.de/entities/document/10.4230/LIPIcs.ECOOP.2024.28
2. Adams, Keep, Midtgaard, Might, Chauhan, Dybvig: Flow-sensitive type recovery in linear-log time, OOPSLA 2011 (only the abstract, which has no times). michaeldadams.org/papers/fast_flow_sensitive_cfa
3. Chevalier-Boisvert, Feeley: Simple and effective type check removal through lazy basic block versioning, ECOOP 2015, 5 versions. arxiv.org/abs/1411.0352
4. The same: Interprocedural type specialization of JavaScript programs without type analysis, 2015. arxiv.org/abs/1511.02956
5. Poirier, Rohou, Serrano: An attempt to catch up with JIT compilers: the false lead of optimizing inline caches, 2025. arxiv.org/abs/2502.20547
6. Bauman and others: Pycket, a tracing JIT for a functional language, ICFP 2015. There, relative to Racket's old JIT compiler: Pycket 2.01 ± 0.77 times as fast, Bigloo 1.51 ± 0.33, Gambit 1.38 ± 0.28.
7. Bigloo 4.7b, `comptime/SawBbv`, `comptime/Cfa`, `*saw-bbv?*` in `Engine/param.scm`; lines counted with `wc`
8. Chez Scheme 10.4.1, `s/cp0.ss`, `cptypes.ss`, `cptypes-lattice.ss`
9. Gambit, a copy of June 2026: `_t-cpu*.scm` without arm and riscv, `_x86.scm`, `_x86#.scm`, `_asm.scm`
10. `all.csv` in ecraven's r7rs-benchmarks, computed here. His machine, his options.
11. Siskind: Flow-directed lightweight closure conversion, NEC, 1999. engineering.purdue.edu/~qobi/papers/fdlcc.pdf
12. A user's post, seen in a search result only: weak evidence
13. Keep, Hearn, Dybvig: Optimizing closures in O(0) time, 2012. schemeworkshop.org/2012/papers/keep-hearn-dybvig-paper-sfp12.pdf
14. Xu, Kjolstad: Copy-and-patch compilation, OOPSLA 2021. arxiv.org/abs/2011.13127
15. PEP 836, 2026. peps.python.org/pep-0836
