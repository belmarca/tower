# Compilers from interpreters

**Language: core** only, so far. Scheme programs can import `(tower specialize)`, but nothing is specialized there. [Which language?](LANGUAGES.md)

You write an interpreter for a small language. If the program it interprets is known when your own program is
compiled, the interpreter can disappear: what is left is the interpreted program, as ordinary code, which the
compiler then compiles like any other. This is called partial evaluation; `src/specialize.scm` does it.

## An example

    (define (run program x)
      (let eval ((e program))
        (match e
          ('x x)
          (('+ a b) (+ (eval a) (eval b)))
          (('- a b) (- (eval a) (eval b)))
          (('* a b) (* (eval a) (eval b)))
          (('if0 a b c) (if (= (eval a) 0) (eval b) (eval c)))
          (('self a) (run program (eval a)))
          (_ e))))

    (define factorial (specialize run '(if0 x 1 (* x (self (- x 1))))))
    (define square+1 (specialize run '(+ (* x x) 1)))
    (print (factorial 10) " " (square+1 7))

`tower prog.scm -o prog --explain` shows what the compiler has made of it:

    specialized in factorial: 228 steps, 11 versions, 0 restarts; 8 operations left
    (define (run~1 x) (if (= x 0) 1 (* x (run~1 (- x 1)))))
    (define (factorial x) (run~1 x))
    specialized in square+1: 58 steps, 7 versions, 0 restarts; 3 operations left
    (define (square+1 x) (+ (* x x) 1))

There is no `match`, no list and no `eval` left. The recursion of the interpreted program became a recursive
procedure. Nothing in `run` was written for this.

## What it is good for

Seconds of CPU time, and in brackets the KB of machine code beyond an empty program. Each interpreter is one or two
pages in `examples/languages/`; `bench/run.py` there measures.

| | interpreted | specialized | by hand, Tower | by hand, C | specialized / by hand |
|---|---:|---:|---:|---:|---:|
| `regexp`: dates in 2 MB of text, 10 times | 1.378 (56) | 0.238 (62) | 0.349 (64) | 0.080 | 0.68 |
| `format`: 200000 lines with columns and lists | 0.372 (21) | 0.334 (26) | 0.316 (24) | 0.143 | 1.06 |
| `vm`: a stack machine, unchanged from `bench/bytecode.scm` | 4.432 (15) | 0.244 (20) | 0.164 (17) | 0.071 | 1.49 |
| `brainfuck` | 0.769 (32) | 0.079 (50) | 0.080 (57) | 0.010 | 0.98 |
| `small`: a functional language with closures | 27.305 (53) | 0.085 (58) | 0.090 (64) | 0.620 | 0.95 |
| `rec`: written in Small, so two interpreters | 32.798 (100) | 0.004 (93) | 0.004 (93) | 0.002 | 0.95 |

So: 6 to 320 times faster than interpreting when interpreting is what takes the time, about as fast as what you would
write by hand, and still 2 to 8 times slower than C, as other programs in this language are. (The C version of `small` allocates
with `malloc`, which is why it is slow.) `format` gains almost nothing: it spends its time on output. `rec` is too
short to compare the last three columns; its residual program is the same as the one written by hand.

Use it when you have an interpreter, or something like one (a pattern, a table that drives a loop, a configuration),
its input is known at compile time, and it is the bottleneck. If the input is known at run time only, it does
nothing for you: there is no compilation at run time, except in the REPL.

## For users

| | |
|---|---|
| `(specialize f a ...)` | a procedure `p`: `(p b ...)` is `(f a ... b ...)`. A procedure of the library: a program may define another one of this name |
| `(specialized e)` | the value of `e`, evaluated in advance as far as possible |
| `(as-unknown e)` | forget that `e` is known (when something would never end) |
| `(as-known e)` | an error at compile time if `e` is not known (to find out why nothing disappears) |
| `(as-named name e)` | what to call a variable or procedure in the residual program: names of the interpreted one |
| `(define-language name (read r) (run i) (session s))` | `(name "text")` runs a program of the language; see below |
| `--explain`; in the REPL `,explain name` | decisions, numbers, and what is left |

Where nobody specializes (in the seed, in the evaluator) all of them have the meaning that the table says, too: only the speed differs. In the REPL, `(define p (specialize f 'known))` works at once, and `,compile`
specializes it, with the values that the arguments had when `p` was defined: each argument is evaluated once. What cannot be written as a constant,
a table for instance, stays the same object, of which the compiler knows nothing.

**Languages.** `examples/languages/small.scm` ends with

    (define-language small (run run-small) (session small-session))

Then `(small "(define (f x) ...) (print (f 5))")` is a program of Small inside of ours. A file with the first line
`#lang small` is one as a whole, compiled with `tower` as usual; `,in small` makes the REPL speak it. Backtraces
show the lines and names of the interpreted program, if it was read by `read-program`, the default, or by a reader
that calls `note-place!`:

    error: car: not a pair: 6
      0 in sum (average.scm:3)
      1 in sum (average.scm:3): x = 5

**Towers.** `examples/languages/rec.scm` is an interpreter written in Small, whose interpreter is written in Tower.
`(rec '((n) (if (< n 2) n (+ (self (- n 1)) (self (- n 2))))) k)` leaves neither: only Fibonacci. That takes 328078
steps and 1.4 seconds of the compiler.

## How it works

The partial evaluator runs the program on *symbolic values*. A value is known (a constant), or unknown (a variable of
the residual program), or something in between: a pair, vector or record made just now, whose fields are symbolic
values; or a procedure, with symbolic values for its free variables. An operation on known values is done at once.
Another one becomes an instruction of the residual program. When a test is unknown, both branches are evaluated.
That is an *online* partial evaluator: it decides as it goes, by what it sees, with no analysis beforehand.

**Calls** are where all is decided. A *version* is a procedure together with all that is known about its arguments.
A table remembers the versions. When a call has the same version as an earlier one, the residual program jumps or
calls there; else we evaluate the body with these values. So the loop of an interpreter over a known program unfolds
until it returns to an instruction where it has been before, and there the residual program gets a loop. A version
used once is part of the code around it. The others become local procedures where possible, placed at their closest
common dominator, or else global ones, `run~1`.

**Continuations.** The evaluator is written in continuation-passing style: it knows what will be done with each
value. So in `(car (if u (cons a b) c))` the `car` moves into the branches, and the pair is never made. Where branches meet
again, the rest is shared if it is large: a version of the continuation, by the same table.

**Objects and state.** Pairs, records and assigned variables that are made here exist at first only in the evaluator,
which also does the assignments; the environments and stacks of interpreters vanish that way. If such an object escapes
(it is passed to unknown code, or stored in something unknown) or two branches have changed it differently, it must be a
real one. We assume that it need not be; if that turns out to be wrong, we note the place in the program where such
objects are made, and start again. Each restart notes at least one more place, so there are finitely many. The order of
effects is always that of the original program.

**What is looked into**: your program; of the library only the basic procedures on lists, and `eval-core`. Everything
else is called.

## Does it end?

Yes, in one of three ways.

1. *There are finitely many versions.* So it is if the interpreter only walks over the known program: the usual case.
2. *Something grows, and is forgotten.* If a version is reached inside of another one of the same procedure, we compare
   them. A number that counts (not one that has been used as an index into known data) becomes unknown after at most
   64 rounds, sooner if there are unknown tests in between or the rounds are large. A list or closure that grows becomes unknown when
   16 versions inside of each other differ in it with unknown tests in between. The residual program is then more general, still right. `--explain` says
   `forgets (i) of loop`.
3. *It gives up*, with an error of the compiler. The limits are 5 million steps, 100000 versions, 200000 operations of
   residual code.

Take a loop that would not end at run time either:

    error: specialized: gave up: too many versions. A call of count-up (count.scm:2) is inside of 100000 others,
    each with different arguments; what keeps changing: n (99999, then 100000). If it need not be known at compile
    time, forget it with as-unknown

This took 1.0 s and 340 MB. Code explodes when several known things change independently of each other: two positions in
two known texts of 400 characters make 160000 versions. That ends the same way ("too much code"), after 1.3 s and
290 MB. Below the limits you get what you asked for: 60 by 60 positions are 3600 versions and 4 MB of C, in 1.0 s. The worst of
our tests that ends takes 2.9 s and 334 MB. (`tests/specialize/errors/`.)

## Limits

- **The interpreter must be visible.** If it comes with `use` from another module, which is compiled separately,
  only its name is known here. The program is right, but not specialized, and the compiler warns. `include` it, or
  compile the program as a whole, with `tower --whole`. What is in one file, with what it includes, is always specialized, and so are files with
  `#lang`, which includes the language.
- **Known data are constants.** Changing them is an error at compile time if it is seen, and otherwise undefined, as for
  every quoted constant. Lists in global variables count as constants only if the program never uses `set-car!` or `set-cdr!`.
- A procedure that is made real in two places is two procedures: do not compare procedures with `eq?`.
- `(specialized e)` cannot use an assigned variable from outside; use a copy. The message says which.
- `error` may return (the debugger can continue with a value), so the code after it is kept.
- With `call/cc` in the program, objects made before a call to unknown code are taken for shared, so fewer disappear.
- Operations made with `define-primitive` ([LOWLEVEL.md](LOWLEVEL.md)) are never done in advance, even if their operands are known. They stay in
  the residual program, in their order, and an object given to one of them is a real one from then on.
- What an interpreter looks up at run time, stays. An environment that is a hash table, or a variable in a box that is filled later,
  costs what it costs. `small.scm` says at its beginning what it does so that nothing of it remains.
- **R7RS programs are not specialized.** `tower-r7rs`, the compiler for them, does not contain the partial evaluator. With `(import (tower specialize))`
  a program gets `specialize`, `specialized`, `as-known`, `as-unknown` and `as-named` with their plain meaning, and the compiler says so.

## What it costs those who do not use it

Programs: nothing. The C code of the 17 programs in `bench/` is the same as before, but for the numbers in generated
names and the line numbers of `lib/base.scm` (in `spectral-norm` a boundary between two parts of the file moves by one procedure, as the names have become longer).
Compiling them takes 1% longer. In instructions of the compiler, counted in each basic block, without the garbage collector (it runs once more
or less by chance, which is 5%): `fib` 243.7 million instead of 241.5, `sha256` 273.8 instead of 271.5, the compiler itself 3209 instead of 3186.
For `fib`, what is left is reading a longer library.

The compiler pays. Before and after, both built from the same main (5c85348) with two jobs, one after the other. (Since then `tower-r7rs` has been built without
the partial evaluator, which saved 26 s of 359, measured in the same way.)

| | without | with | |
|---|---:|---:|---:|
| `make all`, CPU time | 299 s | 358 s | +19% |
| machine code of the compiler | 5.92 MB | 7.04 MB | +19% |
| its C code, `build/stage1.c` | 10.2 MB | 12.4 MB | +22% |

`src/specialize.scm` has 1760 lines, a sixth of `src/`; the rest of the compiler and the library have grown by 220. What could be left out? Nothing makes it
*much* shorter without a loss that users would notice: `--explain` in readable form is 100 lines, forgetting what grows instead of giving up about 130, positions of the
interpreted language 50, local instead of only global procedures some 200.

## The evaluator of Tower itself, and compilers of compilers

`examples/languages/core.scm` applies `eval-core` (lib/eval.scm), which was written to be fast and not for this, to known
expressions. From `(letrec ((fib (lambda (n) ...))) fib)` remains `fib` itself, unrolled once; from a loop over a list that adds up in an
assigned variable, a loop that has the sum as a parameter. What also remains is the registration of
evaluated procedures for the debugger, once at the start. One change in the evaluator was needed: the table of
primitives became a `case`, since a table that others can add to is not known.

So we have the first projection of Futamura: interpreter and program give a compiled program. The second one specializes
the partial evaluator for an interpreter, which gives a compiler that needs no partial evaluator. That does not work here, and we have not tried to
make it work. Why we do not expect it to: the evaluator decides by looking at what is known, and while it is itself being specialized for an
interpreter, the values of the interpreted program are not known; so each "is this known?" stays, with code for both answers, and
nearly all of the evaluator would remain. This is the old reason for *offline* evaluators, where an analysis has answered these questions
before. Besides, it keeps its table of versions in hash tables and restarts with `call/cc`: both would stay as they are.
What one would win is time of the compiler: 0.1 to 1.5 s for our examples.

## Alternatives, and where the ideas are from

From memory, without looking the papers up:

- **Offline partial evaluation with binding-time analysis** (Mix, Similix). It ends more predictably, and applies to itself. But the
  author of an interpreter has to understand the analysis: rewrite code until the right things are "static". Rejected for that.
  From Similix we have the idea that the continuation is part of what is specialized.
- **Supercompilation** also uses what a test has told us about unknown values, and stops when a term contains an earlier one
  (homeomorphic embedding). The comparison with the enclosing version is a simple form of that. The test itself we found too
  hard to explain in an error message.
- **Specializing at run time** (PyPy, Truffle and Graal). There the interpreter is compiled for the program as it runs, on assumptions
  that can be withdrawn. It needs a compiler in every program, and deoptimization. We took the idea of partial escape analysis:
  objects that exist only on some paths.
- **weval** specializes interpreters in WebAssembly by a context that the interpreter names (its program counter) and keeps the rest of the
  code as it is. Very predictable, but closures and environments do not disappear.
- **Lambda dropping** (Danvy and Schultz) for placing versions as local procedures. **"The Trick"** of partial evaluation: `case` on an unknown value with known
  branches makes it known in each.
- **Macros** that translate the language, or staging annotations: they always work, and are what to do if an interpreter is not enough.
  But then one has written a compiler.

## Tests

`make check-specialize`: 82 expressions, evaluated with and without specializing, by the seed and compiled; the languages above; backtraces;
the limits and their messages; the REPL; random programs. `tests/compiler/fuzz/fuzz.py --specialized --modes ...` makes more random ones: each is a
program of the compiler fuzzer inside of `(specialized ...)`, and must do what the seed says without it.

Open: R7RS programs; the source of an interpreter in the interface of a module;
sharing between the residual programs of several `specialized` in one program: each has its own versions.
