---
title: "Tower: where we are"
subtitle: "Report for the owner"
date: "25 December 2026, noon"
---

## In short

Tower is a self-hosting Scheme compiler that writes readable C. It started on 24 December at 02:29; since then there have been about 1280 commits. It has 13,400 lines of compiler, 12,000 of library and 7,000 of C runtime.

- **On ecraven's 53 benchmarks we are the fastest of the four systems we measured**, ahead of Chez, Gambit and Bigloo.
- **On 12 larger programs we are now the fastest as well.** We need 0.81 of the time of the faster of Chez and Gambit. This morning we were about level with Chez.
- **Continuations got much cheaper today.** Leaving a loop early with `call/cc` takes a quarter of the instructions it takes in Chez.

## How fast are we?

### ecraven's benchmarks

53 programs, measured this morning on a lightly loaded machine, one processor, without start-up time. For each program we divide a system's time by that of the fastest system, then take the mean. 1.00 would mean "the fastest everywhere".

| System | Mean ratio to the fastest |
|:---|---:|
| **Tower** | **1.22** |
| Chez 10.4.1 | 1.60 |
| Gambit 4.9.7-86 | 1.70 |
| Bigloo | 1.82 |

Tower is the fastest in 25 of the 53 programs.

### Twelve real programs

These are programs of the size and kind that people write. CPU seconds, the least of 10 to 25 runs, the systems by turns on a fairly quiet machine. "Morning" is Tower before today's work. The last column divides our time by that of the faster of the other two.

| Program | Morning | Now | Gambit | Chez | Ratio |
|:---|---:|---:|---:|---:|---:|
| diff | 0.33 | **0.26** | 0.36 | 0.23 | 1.13 |
| rsa | 0.31 | **0.29** | 0.51 | 0.28 | 1.04 |
| minilang | 0.44 | **0.38** | 0.72 | 0.42 | 0.90 |
| markdown | 0.54 | **0.32** | 0.85 | 0.37 | 0.86 |
| pratt | 0.51 | **0.37** | 1.07 | 0.43 | 0.86 |
| events | 0.27 | **0.24** | 0.45 | 0.28 | 0.86 |
| squeeze | 0.25 | **0.19** | 0.76 | 0.24 | 0.79 |
| json | 0.36 | **0.26** | 0.81 | 0.33 | 0.79 |
| query | 0.41 | **0.29** | 0.61 | 0.37 | 0.78 |
| infer | 0.38 | **0.29** | 0.81 | 0.38 | 0.76 |
| kdtree | 0.31 | **0.22** | 0.36 | 0.32 | 0.69 |
| sheet | 0.22 | **0.17** | 0.72 | 0.39 | 0.44 |

On average we need **0.81 of the time of the faster of the other two**, and 0.42 of the time of Gambit. Chez is ahead in 2 of the 12. Without `sheet`, where we win by most, the average is 0.85.

The first version of this report said 1.31, for a slightly older version and measured on a busier machine. Measured again by turns with today's, the version of this morning was already about level with Chez.

What to keep in mind:

- We looked at where these programs spend their time, and that is how we found what to improve: short strings, ports, string tables, inlining. The changes are in the library and the compiler and help any program. No program was changed for this, and nothing recognizes them. But they are no longer programs that nobody has looked at.
- Chez runs at `optimize-level` 2 with its own hash tables, Gambit with the declarations of ecraven's benchmarks. Procedures of SRFI 1 that they lack come from us, written as in our library.

### Faster by 27% in one day

Instructions of the real programs, in percent less than this morning's `main` (53,861 million together). "Noon" is in `main` (44,308 million). "Now" is the round of the afternoon, in `main` since 13:30 (39,154 million).

| Program | Noon | Now | Program | Noon | Now |
|:---|---:|---:|:---|---:|---:|
| pratt | 15 | 38 | squeeze | 7 | 24 |
| markdown | 32 | 37 | infer | 15 | 23 |
| query | 27 | 36 | diff | 12 | 18 |
| kdtree | 12 | 31 | minilang | 1 | 14 |
| sheet | 22 | 30 | events | 6 | 11 |
| json | 19 | 24 | rsa | 0 | 1 |

Noon: short strings and printing. Afternoon: better inlining, ports, string tables, comparisons of three numbers in line, and fewer tests for space. The times are in the table above.

## Continuations

You asked for calls and continuations first. We compared 23 kinds of control flow with Chez and Gambit, in instructions:

| | Before | Now | Chez | Gambit |
|:---|---:|---:|---:|---:|
| Leave a loop early with `call/cc` | 420 | **133** | 528 | 672 |
| The same loop, never left early | 415 | **177** | 580 | 613 |
| Leave through `dynamic-wind` | 886 | **392** | 551 | 1164 |
| Capture a continuation | 246 | **164** | 217 | 425 |
| Call a captured continuation | 291 | **215** | 216 | 534 |
| Generator of 8 values | 6378 | **5102** | 4039 | 10547 |
| `guard`, nothing raised | 432 | **404** | 583 | 514 |

If a continuation is only used to leave the procedure in which it was made, the compiler makes a jump of it and no continuation exists. This happens ahead of time, in ordinary R7RS programs, without hints. A kept continuation is now one object instead of three.

Being tested: a `guard` that costs 207 instead of 383 when nothing is raised.

**Calls** are the next target. A call with its return takes 18 instructions, in Chez 10. Calls and returns are 24 to 51% of the instructions of real programs.

## How we know that it works

- **R7RS:** of Chibi Scheme's tests, 1302 pass and 16 fail. We also have our own tests, by section of the report.
- **Fixed point:** the compiler compiles itself, and the result compiles itself to the same C, byte for byte.
- **The same compiler run by Gambit** writes the same C. Gambit only runs our program there, so the C is ours and so is its speed. An independent system confirms that ours runs the compiler rightly.
- **Planted errors:** we put known mistakes into the compiler and check that the tests find them.
- **Threads** are tested on several cores with small heaps, sanitizers, and systematic exploration of schedules.

This caught a real bug today. A change that removes tests for space and interrupts made threads miss a wake-up. An operation was wrongly listed as having no effect, so a thread could claim something twice and wait for itself. It never reached `main`. The compiler now rejects such an entry.

## State of the work

| Work | Status |
|:---|:---|
| Expander with sets of scopes, SRFIs, cheaper loops and printing, errors with line numbers | in `main` |
| 15% round, R7RS error messages, unused constants left out, cleaning up after failed builds | passed every check, in `main` since noon |
| Continuations | three of four steps in `main`; `guard` is the last |
| Fewer tests for space and interrupts | in `main`; one more step for returns to come |
| Better inlining, cheaper strings, ports and tables, tables for gdb no longer loaded | in `main` |
| Cheaper reading of the interrupt flag | works, but gains only 0.2% in real programs, and a loop that waits for memory written by C could hang: left out |
| Comparisons of three numbers in line (kdtree −19%), host code from R7RS | in `main` |
| Faster rebuilds: 34 s of processor time after a small edit, not 280 | in `main` |

## Your ideas

**Unsafe programs and hints.** We measured the most that they can give, by telling gcc that no test in the program's own code ever fails. Time, today = 1:

| puzzle | array1 | fft | simplex | most others |
|---:|---:|---:|---:|---:|
| 0.53 | 0.72 | 0.82 | 0.85 | 0.86 to 1.0 |

Now also measured: promises in the source, such as `(assume (vector? v))`. Instructions of the program's own code, today = 1:

| | Promises tested | Promises trusted | Raw doubles, tested | Raw doubles, trusted |
|:---|---:|---:|---:|---:|
| puzzle | 1.05 | 0.32 | – | – |
| fft | 0.95 | 0.70 | 0.48 | 0.28 |
| simplex | 0.90 | 0.53 | 0.76 | 0.42 |
| kdtree | 1.20 | 0.87 | 1.23 | 0.94 |
| diff | 0.95 | 0.72 | – | – |

Promises that are tested hardly help: the compiler finds most of them itself. Trusted ones do help. The best safe gain is vectors of raw doubles, except for programs with many tiny vectors, such as kdtree. And `(<= a b c)` should become two comparisons: that alone took kdtree to 0.83. Nothing of this is built. The proposal is `docs/HINTS.md` on the branch `hints`.

**Generations as a build option.** Possible, but I recommend against it for now. On 12 real programs they save 4% of the time; programs that write a lot get slower (fannkuch by 17%). Collecting small heaps less often, after 32 MB instead of 16, already gives nearly half of the collector's gain: 25% less collector time and 2.5% less total time on 8 real programs. Its price: earley takes 11% longer and 26% more memory, list-ops 33% more memory. That change is on the branch `collector`; its tests are not complete. Generations would pay for programs with hundreds of MB of permanent data, or that need short pauses.

**Arenas.** I recommend against them. Reusing warm memory gained nothing measurable, so the most an arena can save is the collector's time, about 7.5% over 8 real programs and 17% in json. The price is a check at every store, or a promise that no older object points into the arena. Blocks of raw memory for numbers and bytes, managed by hand, already work at the low level. What is missing is a typed block with checked access.

**Ahead of time instead of a JIT.** Counted in four of the real programs: the most that each way of removing type tests could save, in percent of the program's instructions. Nothing is built.

| | diff | markdown | pratt | query | Code size |
|:---|---:|---:|---:|---:|:---|
| **Types over the whole program** | 6.8 | 7.0 | 4.2 | 4.5 | smaller |
| Two entries for each procedure | 1.5 | 6.3 | 1.1 | 1.4 | larger |
| Two versions of loops and joins | 7.4 | 0.5 | 0.4 | 0.4 | larger |
| Always the same type, but nothing proves it | 6.9 | 12.2 | 13.6 | 9.5 | larger |

I recommend types over the whole program: they help in all four, make the code smaller, and decide nothing at run time. My favourite, two entries, pays in only one program of four. The last row is what a JIT could reach before it pays for its guards, or a promise in the source for nothing. Your idea of a statically typed part of R7RS would find little to work on: procedures in which every test can be proved run only 4 to 14% of the instructions.

**C in infix notation.** A design and a draft exist. You will see examples first.

## Questions for you

1. **Hints:** is this order right? Comparisons of three or more numbers, vectors of doubles, `assume` with a trusting build, then unchecked code. I would do the first two in any case, since they are safe.
2. **Type checks:** build the analysis of types over the whole program? Modules compiled separately, `eval` and the REPL would keep their tests.
3. **Generations:** close the question with "no", and keep the branch as a record? Take the 32 MB limit, with its price?
4. **R7RS as the default** for files without `import` and for the REPL? Today it is the core language.
5. **Arenas:** drop them, and build typed blocks of raw memory instead?

## What we owe to others

Among others: sets of scopes (Matthew Flatt), equality of shared data (Adams and Dybvig), the layout of hash tables (Python; Raymond Hettinger), Fibonacci hashing (Knuth), regular expressions (Thompson, Pike), tests by Chibi Scheme (Alex Shinn), the r7rs-benchmarks kept by ecraven, and lessons from Gambit and Chez. The full list is in `docs/CREDITS.md`.

## A bug in Gambit

With Gambit 4.9.7-86, `gsc -exe` compiles this program wrongly, while `gsi` runs it correctly. It may interest Marc Feeley.

```scheme
(define (g l) (values (list 1) l))
(define (f x) (let-values (((a b) (g x))) (cons a b)))
(display (f 2))
```
