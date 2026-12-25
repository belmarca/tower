# The expander: sets of scopes, and a tower of phases

**Status**: everything up to *Later* works, except where it says *open*.

R7RS programs were expanded with renaming (Clinger and Rees), and their macros are `syntax-rules` only. We want macros
that are procedures, hygienic, at every level; so identifiers must be values that a procedure can hold, compare and make. The model is
Matthew Flatt's, *Binding as Sets of Scopes* (POPL 2016): an identifier is a symbol with a set of scopes; each binding form makes a scope and
adds it to all that it encloses; a reference means the binding of that symbol whose set is the largest subset of its own.

    (import (scheme base) (tower syntax))
    (define-syntax while                                            ; `break' is meant to be captured
      (lambda (stx)
        (syntax-case stx ()
          ((k test e ...)
           (with-syntax ((break (datum->syntax #'k 'break)))
             #'(call/cc (lambda (break) (let loop () (when test e ... (loop))))))))))

## Forms and scopes

**A form is always understood together with a set of scopes**, that of the place where it stands: `(expand-r7rs x scopes)`, where
renaming had an environment. What the reader gives stays plain pairs and symbols. A *syntax object* is a record `(datum scopes)`: "add these scopes to everything
in there". It is made only where a form leaves its place: a macro's operand, a name that a template inserts. Descending into it joins the two sets.

- This is the lazy propagation that keeps expansion fast: adding a scope to a form of any size is one step, and a program without macros
  allocates no syntax objects at all. Quoted constants are not copied, and may be circular.
- **Lines** stay where they are, in the table from the reader's pairs to file and line. The datum in a syntax object *is* the reader's pair, so
  `(syntax-source stx)`, errors in transformers and backtraces find it through any number of macros.
- *Rejected*: a record for each node, as in Racket. It costs memory for each pair of each program, and all of our code would have to unwrap.
  *Rejected*: marks and substitutions (`psyntax`): as fast, but two mechanisms, and hard to explain; bodies and modules are special cases there.

**A set** is a list of scopes, the newest first, ending in that of the module. A new scope is always the newest: adding it is one `cons`. Sets are interned (each
scope knows the sets that start with it), so equal sets are `eq?`, and `bound-identifier=?` compares two pointers.

**What a macro returns is expanded with the empty set**, not with that of the place of use: its operands carry the full set of the place already, inserted
names carry that of the macro's definition, and neither may get the other's. Only scopes made afterwards, by binding forms in or around the result, are joined to it. Hence the
*invariant of joins*: **every scope of the outer set is newer than all scopes in the object**, so the join is a prefix put before a list. It is checked at each join, which costs one comparison. What could break it:

- A syntax object that a transformer kept from an earlier expansion, or got from `local-expand`: it is part of a result, so the outer set is empty.
- `datum->syntax`, `define-macro`, and `eval` of data with syntax objects inside: the new scopes are for the raw parts only, and may be old. So these never wrap a datum that
  contains syntax objects: they go through it, and leave the objects as they are.

**A binding** `(symbol set phase meaning)` is kept in the newest scope of its set: a short list, or a table in the scope of a module. A lookup walks down the
identifier's set, as others walk through an environment. If a binding's set is exactly the rest of the list from there on, all other candidates are
subsets of it, and the search ends: that is nearly every lookup. Otherwise it goes on, and two candidates of which none contains the other are the
error `x is ambiguous here`, with both places. What a binding leads to is a variable, a global, a form, a macro.

## Definition contexts

- A binding form has **one** scope for its body. Racket has two for each body (an outside and an inside edge). The outside edge is needed: it keeps what
  the body contains apart from what macros from elsewhere insert. The inside edge is not: all that a macro inserts has the new scope of that
  expansion, so what it defines cannot meet anything else. That is an argument, not a proof. `tests/r7rs/4.3-scopes.scm` has the examples of the paper that `syntax-rules` can express, and more
  macros that define, in bodies, names that are also their operands'; Guile gives the same 50 answers.
- If a body with parameters contains definitions, they get a scope of their own when the first one is found, added to all forms of the body so far.
  Bodies without definitions pay nothing.
- **Use-site scopes** as in the paper: the operands of a macro that is used in the same context where it was defined get a further scope, which is
  removed from names that are then defined. Macros from elsewhere (all of the library's) do not need it. **One difference from the paper**: it is not removed from a name that has since
  become part of another macro's template, and is inserted by that. In the paper's `def-m`, where a macro defines `x` and a macro whose expansion defines the user's `x`, removing it
  makes the reference to `x` ambiguous. Here it means the first one, as with renaming, in Guile, and in Tower before.
- A variable knows whether we are in its scope, and at which phase. If a macro smuggles an identifier out of a binding, or a transformer mentions a
  variable of run time, that is an error with the name, not a wrong program.

## Macros

A transformer is a procedure from a syntax object to a syntax object. Its input gets a new scope, and in its output this scope is flipped: what was
inserted has it, what was passed through has not. Usually it is still the newest and the flip is a pop; after a `local-expand` in the transformer it is
not, and has to be looked for. A raw symbol in the result is an error: it would have no scopes. `syntax-rules` and `syntax-case` share **one matcher and one filler of templates**, which work on patterns translated
in advance. `syntax-rules` is built in, not a macro on top: as it only moves its input, it skips the flip and marks just the inserted names.
That is less work than renaming was. (*Rejected*: `syntax-rules` as a `syntax-case` macro. More elegant, but all R7RS programs would run the
evaluator for each macro of their own.)

`(tower syntax)` exports, with the meaning of R6RS: `syntax-case syntax with-syntax quasisyntax unsyntax unsyntax-splicing datum->syntax syntax->datum identifier?
free-identifier=? bound-identifier=? generate-temporaries make-variable-transformer syntax-violation`; from Racket `begin-for-syntax define-for-syntax syntax-local-value
local-expand syntax->list syntax-source`; and `define-macro` with `gensym`. The reader knows ``#' #` #, #,@``. Macros may be used as identifiers (`x` alone, `(set! x e)`).

- `define-macro` makes a transformer that takes the operands without scopes, and whose result stands where the macro is used.
- The value of a macro can be anything: `syntax-local-value` gives it to other macros.
- `(local-expand stx stop ...)` expands macros at the head until there is a form that is none, or one of `stop`. Full expansion to syntax is **not** offered:
  our expander goes from syntax to the core language in one pass, and turning that back would be a second expander.

## Phases

Code that runs while expanding is at phase 1, what expands that code at phase 2, and so on, without a limit. A binding belongs to one phase.

- `(import (for-syntax (my helpers)))` imports for phase 1 only: the library is loaded and run in the compiler, and is not part of the program. It takes any number of
  import sets, and nests: `(for-syntax (for-syntax (my helpers)))` is for phase 2.
- `define-for-syntax` and `begin-for-syntax` define and run at the next phase, in the order of the text.
- **An identifier without a meaning at phase n means what it means at phase n-1**, in an instance for phase n of the library it is from, made when first needed. So
  `(import (scheme base) (tower syntax))` is enough to write `lambda` and `car` in a transformer. A variable of the module being expanded has no such instance: `helper is a
  variable of run time; use define-for-syntax`. *Rejected*: Racket's rule, that everything must be imported for each phase. It gives the same answers for all
  programs that it accepts, except where a local variable of run time hides an import. The fallback is also what makes the templates of a macro work one phase up.
  It is in one place, `binding-of`, and is one line.
- **What runs it**: `lib/eval.scm`, on the core forms that the expander gives, as for `eval`. The standard library is the compiler's own, compiled, and shared
  by all phases. Libraries of the user have one instance per phase: `(a b)x` is there the global `1:(a b)x`, as `f` is `macro:f` in the core. So `tower run`, where program and
  compiler are one process, does not mix them up. Macros themselves are shared by all phases. *Rejected*: compiling transformers with gcc, 0.2 s for each.
  The seed is not concerned: it runs the core's compiler, which does not contain this.
- A module's code for phase 1 and above exists once, whatever phase it is used at: `f` of `define-for-syntax` is `1'main:f`. Only the libraries' variables of run time are there once for each phase.
- A library becomes part of the program when something at phase 0 imports it (`link!`), so one that is only imported `for-syntax` does not.
- `(syntax x)` at phase 0 is allowed, as libraries for transformers need it. In a compiled program it fails when it is evaluated, with a message about an unbound variable: *open*, a better one.

## Libraries compiled separately, and reproducibility

A program is still compiled together with its libraries. When that changes, an interface needs for each exported macro: of `syntax-rules`, the translated rules; of a
procedure, its expansion in the core language, which interfaces can already hold; the same for `begin-for-syntax`; and syntax constants as datum and scopes, which are
numbered within the library, and made anew, in that order, when it is loaded. This design keeps to what that needs: patterns and templates are data, not closures.

Numbers of scopes never get into the output. Names that a macro defines at top level are `counter~1` in the C code, numbered per name and module, where renaming had a global count: so
**these names changed once**, and an unrelated macro use no longer changes them. All other C stayed the same, byte by byte. Expanding phase 1 does not
advance the counters of phase 0. A transformer can of course read the clock; that is the program's affair.

## The core's `define-macro`: one expander or two?

One is the right end. More than a sixth of `src/expand.scm` and a part of `src/modules.scm` (`taken`, stand-ins, `(%library error)`, `expand-with`, `own-name`) exist only because a symbol
cannot say where it comes from; with scopes, a macro of the library or a module inserts names that have its scope, and all this goes away, while operands
stay unhygienic. But the core's expander compiles the compiler, must run in the seed, and has other rules for modules. So: **not in this step**. Scopes, sets and
lookup are a file of their own, `src/scopes.scm`, in the language that the seed runs, so that `src/expand.scm` can take it over next.

## Introspection

`,expand form` in the REPL shows every step until nothing is left to expand: the macro, where it was defined, and the form before and after. A name that a macro has inserted is
shown as `tmp.1`, with the number of the step, unless it is known to mean something else. It is one hook, `note-step`, where macros are applied. *Open*: the same as data, for programs. A definition of a macro in
the form takes effect.

## Later

**Languages as libraries.** Racket expands applications, constants and module bodies as `(#%app f x)`, `(#%datum . 5)`, `(#%module-begin form ...)`, with the scopes of the form around them, so a
library can give them another meaning. Here the same is possible: the set of the place is at hand wherever a form is expanded, `(lookup '#%app scopes)` is one more lookup there, and a
module's forms are expanded by one procedure. Nothing in this design is in the way; nothing of it will be built now.

## Files, tests, costs

    src/scopes.scm      scopes, sets, syntax objects, bindings, lookup            165 lines
    src/patterns.scm    matcher and templates, for all kinds of macros            173
    src/r7rs.scm        libraries, contexts, forms, lookup at phases              997   (944 with renaming and syntax-rules)
    src/phases.scm      (tower syntax), phases, the steps for ,expand              241

`tests/compiler/scopes.scm` tests the first two alone, in the seed too: lookups on random sets of bindings are compared with the definition. `tests/r7rs/tower-syntax-case.scm` has what
Guile has too, and it gives the same answers; `tower-syntax.scm` has phases 0 to 3, a library at three phases, state, `local-expand`, syntax objects that are kept for a later expansion, and the errors,
among them an ambiguous name.

Instructions to expand a program once, in millions, counted with `tools/count-blocks` (the compiler built with `-O1`; 11 expansions less one, divided by 10; garbage collection included):

| | renaming | sets of scopes | |
|---|--:|--:|--:|
| Chibi's R7RS suite, 1800 lines | 98.3 | 87.4 | 0.89 |
| `tests/r7rs/tower-threads.scm` | 13.7 | 13.1 | 0.95 |
| `tests/r7rs/4.2-derived.scm` | 10.9 | 8.2 | 0.75 |
| `tests/r7rs/6.2-numbers.scm` | 6.7 | 6.8 | 1.01 |
| `tests/r7rs/4.3-macros.scm` | 2.7 | 3.8 | 1.41 |

Defining a macro costs more than it did, as its rules are translated then, and using it costs less. Measured apart, with 40 macros of three rules, without the runtime's share: 49,000
instructions for a definition instead of 9,000, and 35,000 instead of 52,000 for a use that takes three expansions. The last program in the table contains 30 `syntax-rules`.

A program that uses `eval` contains the expander: `tests/r7rs/tower-eval.scm` got 5.6% larger, 2,697,008 bytes instead of 2,553,944. The code of `scopes.scm` and `patterns.scm` is 59 KB of that;
`r7rs.scm` did not get smaller, although renaming and its `syntax-rules` are gone, as the forms now handle syntax objects.

With `syntax-rules` alone there are no other answers: the expander with renaming passes all of `4.3-scopes.scm` as well.

**With phases** (the table is from before them), expanding takes 2 to 3% more instructions of the program itself. Of these, in thousands, for the same macro of three rules:

| | renaming | `syntax-rules` on scopes | with phases | as `syntax-case` in a `lambda` |
|---|--:|--:|--:|--:|
| a definition | 9 | 47 | 48 | 149 |
| a use, three expansions | 52 | 35 | 36 | 50 |

A profile of definitions shows a third of the time in `lookup`: for each name in a rule we ask whether it is the ellipsis, and whether it is `_`. Since special forms are
compared by their names, without looking up the other side, definitions take 7% less than in this table, those with `syntax-case` 10%. A definition takes about 4 µs. `phases.scm` adds
158 KB, 5.8%, to a program that uses `eval`.

## Decided

1. Phases fall back to the one below. The owner has not seen this yet; strict is one line.
2. The core's `define-macro` is for the next step.
3. `let-syntax` keeps a scope for definitions in its body, as before (R7RS leaves it open; R6RS splices them into the context around it).
