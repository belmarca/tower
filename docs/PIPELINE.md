# From source to machine code: the pipeline

What happens to a program, in which order, and why in this order. The first part describes the compiler as it is on 29 December 2026; *Where we want to go*, at the end, is in part a plan, and says what is built.
Details are in [IR.md](IR.md), [TYPES.md](TYPES.md), [DIRECT.md](DIRECT.md); the lower half is in [LOWER-IR.md](LOWER-IR.md).

    source text
      | read                                   lib/read.scm
      v
    forms
      | expand: macros, names, libraries       src/expand.scm (core), src/r7rs.scm (Scheme)
      v
    CORE, a tree: 15 or so forms               docs/LANGUAGE.md
      | optimize: inline, fold, drop           src/optimize.scm        whole program, on demand from the main program
      | specialize, if asked                   src/specialize.scm
      | clauses, downward, forwards            src/clauses.scm, src/downward.scm, src/forwards.scm
      v
      | lower: closures, loops, joins          src/lower.scm
      v
    IR, a tree in which each result has a name docs/IR.md
      | clean                                  src/improve.scm
      | places: types of the whole program     src/places.scm          repeated until nothing changes
      |   and the kinds of objects there are   src/kinds.scm           only with --whole
      | specialize-types, sweep                src/improve.scm, src/facts.scm
      |   and inline, in the same walk         src/inline.scm
      | check                                  src/ir-check.scm        always; a mistake stops the compiler
      v
      | leaves, direct                         src/leaves.scm, src/direct.scm   procedures that become ordinary C functions
      | live, frames                           src/live.scm, src/blocks.scm     what each call saves, and where
      | cut, share, check                      src/cut.scm, src/segment-data.scm
      v
    SEGMENTS, trees that refer to each other   docs/LOWER-IR.md
      | write; counted loops                   src/backend-c.scm, src/counted.scm
      v
    C text
      | gcc -O2                                nearly all of the time is spent here
      v
    machine code

## An example

    (define (sum-list l)
      (let loop ((l l) (acc 0))
        (if (pair? l) (loop (cdr l) (+ acc (car l))) acc)))
    (define (sum-of f l) (if (null? l) 0 (+ (f (car l)) (sum-of f (cdr l)))))
    (print (sum-list '(1 2 3)) " " (sum-of (lambda (x) (* x x)) '(1 2 3)))

**IR**, from `build/tower-compiler example.scm --library lib/ --ir`, with line breaks added and descriptions for error messages left out:

    (proc sum-list (l.3951) #f 0
      (loop loop.8873 (l.3953 acc.3954) (l.3951 '0)
        (if (pair? l.3953)
            (let t.8874 (%cdr l.3953)
              (let t.8875 (%car l.3953)
                (let t.8876 (+ acc.3954 t.8875)
                  (goto loop.8873 t.8874 t.8876))))
            (return acc.3954))))

    (proc %main/sum-of-1 (l.3963) #f 0
      (if (null? l.3963)
          (return '0)
          (let x.3964 (car l.3963)
            (let t.8920 (* x.3964 x.3964)
              (let t.8921 (%cdr l.3963)
                (call v.8922 (known %main/sum-of-1) (t.8921)
                  (let t.8923 (+ t.8920 v.8922) (return t.8923))))))))

What has happened, and who did it:

| Seen in the IR | Because of |
|:--|:--|
| the named `let` is a `loop`, not a closure | lower |
| `%car` instead of `car`: after `(pair? l)`, no test is needed | specialize-types |
| in `sum-of`, `f` is gone: a copy of the procedure knows `(lambda (x) (* x x))` | optimize |
| there `car` still tests, as `l` is only known not to be `()`; `%cdr` after it does not | specialize-types |
| the copy calls itself as `known`: no test that it is a procedure, or of the number of arguments | optimize, lower |

**C** for the second one. A call ends a segment; what comes after it is another one, which finds its variables in a frame:

    SEGMENT(f__mainOVERsum_of_1) {
        word l_1 = a1;
        if (l_1 == NIL) { RETURN(FIX(0)); }
        POLL(f__mainOVERsum_of_1, 1);
        if (UNLIKELY(!(IS_PAIR(l_1)))) TRAP(...);
        word x_1 = CAR(l_1);
        word t_1; MUL(t_1, x_1, x_1, TRAP(...));
        word t_2 = CDR(l_1);
        FRAME(1, f__mainOVERsum_of_1_r1); SAVED(1) = t_1;
        JUMP1(f__mainOVERsum_of_1, UNUSED, t_2);
    }
    SEGMENT(f__mainOVERsum_of_1_r1) {
        word v_1 = a1;
        word t_1 = (SAVED(1));
        POP_FRAME(1);
        word t_3; FIX_OP(t_3, t_1, v_1, FIX_ADD_OVERFLOWS, TRAP(...));
        RETURN(t_3);
    }

`FIX_OP` instead of `ADD`: `(* x x)` traps if it is no fixnum, and so does the result of the call, so only the overflow is left to test.

The two lines of the loop of `sum-list` are in the C **three times**: in a C function for calls from which nothing can go wrong, in the segment of the procedure, and in one for the loop, where it goes on
after an interruption. The compilers themselves are built with `--small`, which writes such a loop once ([LOWER-IR](LOWER-IR.md)): 27,000 lines of Scheme, with the library, are 626,000 lines of C, tables included. That is 23 for one; until 28 December it was 45.

## Why this order

1. **What costs little and removes much comes first.** The optimizer starts at the main program and visits only what is used, so what nobody calls is never looked at by a later pass. It folds constants while it walks,
   so a branch that cannot be taken is dropped before anything in it is analyzed.
2. **Inlining before types**, as a copy in its place knows more about its arguments. The price: what only the types tell comes too late for the inliner. See below.
3. **Types of the whole program after all rewriting of core**, as they cost most: they need a fixed point.
4. **Each level is left once.** Nothing goes back from the IR to core, or from C to the IR.

## How to look at it, today

| What | Compiler | REPL |
|:--|:--|:--|
| after macros | `tower --to core f.scm` | `,expand (when a b)` |
| core after inlining; the IR before and after improvement | `tower --to optimized`, `lowered`, `ir` | |
| segments: what the C is written from | `tower --to segments` | |
| IR | `build/tower-r7rs f.scm --library lib/ --ir` | `,ir name` |
| graph of control flow | `tower cfg f.scm` | `,cfg name` |
| C, C without macros, assembly | `-o f.c` | `,c name`, `,cpp name`, `,asm name` |
| what the partial evaluator did | `--explain` | `,explain name` |

After each stage one can stop: `tower --to core`, `optimized`, `lowered` or `ir`, and a program can do the same, change what there is, and go on: see below.

## Where we want to go

The user of this section is somebody who writes a pass, a linter, or a compiler for another language in Tower.

### Two IRs, no more

**Core** is the language in which programs come in, a tree, and what an `ast` module will give you. The **IR** is what is optimized. For the back ends it is cut into [segments](LOWER-IR.md): the same nodes, but several trees that refer to each other.
So there are core, which is a language and not an IR, and two IRs. A pass goes from one of these to the same one or to the next one, and each has a grammar, a printer, a reader and a checker.

### A program can get them

Built, on 29 December 2026: `(tower compiler)`, `(tower ast)` for core, `(tower ir)`. [COMPILER-LIBRARY](COMPILER-LIBRARY.md) is the manual, with complete examples: a linter, a pass, a compiler for another language.

    (define (add-instead node)                                            ; x * 2 -> x + x
      (if (and (ir-operation? node) (eq? (ir-operation-name node) '%wrap*) (equal? (cadr (ir-operation-operands node)) ''2))
          (let ((x (car (ir-operation-operands node)))) (make-ir-operation '%wrap+ x x))
          node))
    (compile-file "example.scm" "example" `(after ir ,(lambda (program) (ir-map add-instead program))))

| Wanted | |
|:--|:--|
| Data in, data out: what is written can be read, and compiled | built for core and the IR; a test does it with the compiler itself |
| Constructors, predicates, accessors, so that a change of the representation does not break programs | built, from one description of each grammar: src/nodes.scm |
| The checker runs after a foreign pass, and names it | built. The IR is checked by src/ir-check.scm, core by `check-core` |
| Several compilations in one process | built, one at a time: src/state.scm |
| The same in executables; in programs in the core language | planned |
| The [lower IR](LOWER-IR.md) as data | planned |

The source goes through one procedure, `stage` in src/compile.scm, at each of the four places. Whoever sets it can stop there; for all others it calls what comes next, and costs nothing.

**The state of the compiler** is still in global variables. We have left it there, and exchange their values when another compilation goes on. What we did not do:

- *A context as an argument of each procedure*: some 300 variables and tables, longer code, and slower.
- *Procedures that reset the variables, registered in each file*: the first one forgotten is an error that shows itself only in the second compilation. And a program stopped at a stage could not go on after another one was compiled.
- *A process for each compilation*: nothing to exchange, but a pass could not have a side effect, or keep a node.

A macro finds the variables in the sources of the compiler, so nobody has to remember anything.

### Attributes instead of fields

An attribute grammar (Knuth, 1968) says for each kind of node how its attributes follow from those of its neighbours. *Synthesized* ones come from below: which variables are needed here, does this allocate, can it fail, what does it cost.
*Inherited* ones come from above: what is known here (`l` is a pair), is this in tail position, whose code is it. We already compute all of these, each with a walk of its own, in improve.scm, live.scm, backend-c.scm (`segment-cost`, `boxes`, `place-tests`) and leaves.scm.
Loops make some of them depend on themselves; then one starts with the best guess and repeats until nothing changes (circular attribute grammars; Farrow, 1986), as places.scm does.

What we want from that is the discipline, not a generator of compilers:

    (define-attribute (allocates? node)                                   ; planned, not built
      ((let x s t) (or (allocating? s) (allocates? t)))
      ((if c a b)  (or (allocates? a) (allocates? b)))
      ((call . _)  #f)                                                    ; another segment pays for what follows
      ...)

An attribute has a name and one definition; it is computed when first asked for, and kept. **What a pass rewrites is a new node, which has no attributes yet.** This is what a tree with many annotations is dangerous for: a fact that was true before the last pass.
Tools could ask for attributes as well, and the printer can show them: `--ir types,live`.

### The order, then

The question "simple facts early, or strong facts late?" is known as the phase-ordering problem. Three answers:

| | | |
|:--|:--|:--|
| **Repeat all passes** until nothing changes | LLVM and GCC repeat some | simple, and slow: most of the work is done for nothing |
| **Do it together**: analysis and rewriting in one walk, so that each uses the other's results at once | Wegman and Zadeck, 1991; Click and Cooper, 1995 | what `specialize-types` does: a test that is decided removes a branch, whose facts then do not count |
| **Keep all versions** in one graph, choose at the end | equality saturation: Tate and others, 2009; egg, 2021 | strong for arithmetic, too heavy for whole programs |

We suggest the second, with one second round, only where the first has found something:

    1. drop what is not used, fold constants                    cheap, removes most
    2. inline what is small or called once                      cheap
    3. facts about the whole program                            expensive, once
    4. inline where facts have named the procedure              only these places
    5. facts again, for the procedures that 4 has changed
    6. lower

Built, with two differences: lowering comes before 3, as the facts are about the IR; and 4 and 5 are one walk, not two. That is the next section.

### Inlining where the facts have named the procedure

    (define-record shape area-of)
    (define (square-area x) (if (< x 0) 0 (* x x)))
    (define square (make-shape square-area))
    (define (total shape l) (if (null? l) 0 (+ ((shape-area-of shape) (car l)) (total shape (cdr l)))))

Which procedure `(shape-area-of shape)` is, only places.scm can say: all shapes of this program hold `square-area`. So the optimizer of core left the call, and we have in `total`

    (let t.9059 (car l.3985)
      (call v.9060 (known square-area) (t.9059)
        (let t.9061 (%cdr l.3985) ...)))

`specialize-types` walks through `total` for the last time and comes to this call. Now the body of `square-area` takes its place (src/inline.scm), and the walk goes on *in the body*,
knowing about `x` what it knows about `t.9059`:

    (let t.9059 (car l.3985)
      (join join.9710 (v.9060)
          (let t.9061 (%cdr l.3985) ...)
        (if (< t.9059 '0)
            (goto join.9710 '0)
            (let t.9711 (* t.9059 t.9059) (goto join.9710 t.9711)))))

- **One walk.** The body is the one from before its own types were known, so nothing is rewritten twice, and there is no second round of facts. They stay right: what is known here about the
  arguments is at least what is known about the parameters, which stand for all calls.
- **What holds after it:** a procedure that was called at one place, and has at most 200 operations, is a part of its caller; one of at most 5 is, too, wherever it is known. If nobody mentions a procedure any more, it is gone:
  `improve-what-is-used` goes from the main program to what is mentioned, and improves only that.
- **What stays the same:** the order of evaluation, as arguments are atoms already; tail calls, as a body in place of a tail call keeps its own; and what errors say, as each operation takes its origin with it ([IR.md](IR.md)).
  Backtraces can only gain frames: the body of a procedure that was called in tail position is now in the frame of its caller, and both are named.
- **What is not inlined:** a procedure that calls itself, directly or through others, unless there is one call from outside; one with a loop, but in tail position; one that never returns; one with several
  results and calls inside, where the call is no tail call: then the back end copies what follows. And nothing for which the program says `(declare (not inline))`; `(inlining-limit n)` counts here, too ([HINTS.md](HINTS.md)).
- **It is taken back** if the procedure could be a leaf before ([DIRECT.md](DIRECT.md)), and cannot be with the body in it.

What it saves, and what was not worth it, is in [PERFORMANCE.md](PERFORMANCE.md), *Inlining in the IR*.

**A rule for all passes:** each one can be left out by an option, the program must still be right, and `tools/` can say what each saves in instructions and costs in time. A pass that saves nothing is removed.
