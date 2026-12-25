# Code of the host, written in place

**Status**: a design, not built. What it says about the present system, gcc, sizes and instructions was tried on 25 December 2026, with
prototypes that are not in the repository; what is a guess says so.

    (define (hypotenuse a b) \c:double{ sqrt(`a:double * `a + `b:double * `b) })

A backslash leaves Scheme, a backquote returns to it. That is the syntax of Bélanger and Feeley's interfaces from Gambit to JavaScript (2021) and
Python (2022), "in the spirit of Scheme's quasiquotation"; what is different here is that the text is C, compiled with the program, and has types.

## 1. Surface

| | is read as |
|---|---|
| `\c{ text }` | `(host-code (c " text "))` |
| `\c:double{ f(`x:double, `(car l):int) }` | `(host-code (c " f(" (x double) ", " ((car l) int) ") ") double)` |
| `\a*x+b`  `\(a + b) * c` | `(infix (+ (* a x) b))`  `(infix (* (+ a b) c))` |

- **Tagged blocks**: a name, perhaps `:type`, then `{`, up to the brace that closes it. The name is that of a language, as in the bodies of
  `define-host`: nothing is about C except what is between the braces. The reader finds the end by the tokens of the C family.
- **Expressions** end at white space outside of parentheses, as in the paper. A name with `{` right after it is a block; no expression looks like that.
- After a backquote comes a Scheme datum. A name ends where names end in Scheme, and at `:` `,` `{` `}`: `` `n-1 `` is the variable `n-1`, `` `n - 1 ``
  or `` `(- n 1) `` is a subtraction. A name that itself contains one of these goes into parentheses: `` `(begin a:b) ``.
- It is an abbreviation, like `'x`. Every use can be written without it, macros see lists, strings and symbols, and `write` prints the list, which reads back as the same.

**R7RS.** By the grammar of 7.1.1 no token starts with a backslash, and it is not among the characters of identifiers, so no correct program contains
one there and none changes its meaning. (It is not on the list of what is reserved for extensions either; braces are.) Today we read `\x` as a symbol,
as Guile does; Gambit reads `(six.infix ...)`. *An import is needed for the meaning, not for reading*: the reader comes before all imports, so it
always knows the notation, as it knows `#'x` already; `host-code`, `infix`, `define-host` and the others are exported by `(tower host)`. Without it, the error
names the library to import. *Rejected*: a directive `#!infix` at the start of the file: a second switch that says nothing more.

**`read` in a program** stays as it is, to the byte: the extension is for source files and the REPL, in `src/infix.scm`, not in `lib/`. The price: a
program that reads programs does not understand it. *The alternative* is one reader for all, and some 2 KB (a guess) in every program that calls `read`.

**Editors.** Brackets must be balanced in the C text, so most text is no problem. But `;` starts a comment in Scheme: in Emacs, a `for (...; ...)` on one line makes
`forward-sexp` fail with "Unbalanced parentheses". Ten lines of Emacs Lisp, tried, mark the block as one unit, and it works. Strings do not have this problem.

## 2. How much C do we parse?

| | lines | |
|---|--:|---|
| (a) tokens and balanced brackets, splices, types | 64 | prototype |
| (b) C's expressions, to s-expressions | 58 | prototype |
| ... and what the operators mean | 25 | guess |
| ... and statements: `return` in the middle, `break`, declarations | 100 to 150 | guess |
| Gambit's parser for C, JavaScript and Python; its expander | 1778; 731 | counted, `lib/_io.scm`, `lib/_six/` |

**For C: (a).** We never have to understand C, only to find its end and the splices. So everything passes: `asm`, intrinsics, macros, `#include`, the next standard. The scanner knows
strings, characters, both comments, and `1'000'000`. It fails on brackets that do not balance, as an `{` in each branch of an `#if`; that is an error with line and column, and the
answer is a string. With a grammar we would need the types of C as well (`(a)*b` is a product or a cast), and would get a compiler for a part of C, beside a complete one.

**For our own language: (b), expressions only**, and separate: `\a*x+b` is a tree with the operators of C, of which the macro `infix` makes
`(+ (* a x) b)`. This is the paper's division: *the reader knows the notation, a macro decides the meaning*; a library for another language exports another `infix`. In `define-primitive` it
helps where prefix is worst, and our compiler checks the result as always, for all targets:

    (set! h \(h ^ `load-byte(p + i)) * 0x9E3779B97F4A7C5)       ; (* (bitwise-xor h (load-byte (+ p i))) #x9E3779B97F4A7C5)

*Rejected: statements for `define-primitive`.* They would be the largest part, and say what `let`, `cond`, `for` and our macros say already, without macros. An honest doubt remains
about (b): it does nothing for C, and could be left out.

## 3. Types at the border

- **In `define-host`, nothing changes**: types are in the head, the text uses parameters by name. `\c{...}` is accepted wherever `(c "...")` is.
- **In an expression, a splice has its type written**, `` `x:double ``, with the types of [HOST.md](HOST.md), also `` `f:(maybe file) ``. Once is enough: a later `` `x ``
  is the same value. A splice without any type is an error when compiling. So is a block that is an expression without a type for its result; one with statements and no type gives no value.
- Each is checked when the code runs: `prog.scm:12: x is not of type double: a`.
- Splices are computed once, from left to right, before the C code. C gets a `const` copy, so assigning to one is an error of the C compiler, not silently lost.

*Rejected*: types from what the compiler knows about `x`: they would change with the optimizer, and with them the meaning of `` `x / 2 ``. What the compiler knows removes the *check*, as
today. *Rejected*: a type chosen when the program runs, as Python's FFI does: right for Python, but C needs to know before.

## 4. Names

**The expansion** is the paper's: there, `` \print(1+`i) `` becomes `lambda ___1: return print(1+___1)`, evaluated once and kept. Here a block becomes an unnamed `define-host` with a
parameter for each splice, made when compiling, and a call of it. The rest of the system sees nothing new.

- *In C*, `` `x `` is a parameter `x_`; if the text contains that name, or another splice has it, one with a number. So the text cannot capture a splice: a local `x` in C is not the `x` of Scheme.
- The text is at the start of the file, before our own headers; it sees only `runtime/c/host.h`, whose names all start with `host`.
- *In Scheme*, a splice is an ordinary form in a list. A macro's template inserts it with the scopes of the template, and replaces pattern variables in it; the text, a string, is
  not touched. A macro that wants to put something into the *text* builds the list: `` `(host-code (c ,(string-append ...)) int) ``. Terra (DeVito and others, 2013; from memory) has one lexical
  scope for both languages, with escapes that insert code; names of C in our text are C's only.
- *Not possible*: the `#include` a macro's text needs is in the module that defines the macro; users in other modules must repeat it. Open.

**Lines and columns.** The text is emitted after `#line`, indented as in the source, and `x_` is as wide as `` `x ``, with blanks for the type. Tried with gcc 16, which then shows our file:

    p.scm:2:37: error: ‘undeclared’ undeclared (first use in this function)
        2 |   (+ 1 \c:double{ sqrt(`x:double) + undeclared }))
          |                                     ^~~~~~~~~~

## 5. Instructions by hand

Three functions, written with the strings of today, called in a loop of ordinary code with nothing known about the arguments. gcc inlined all into the loop, without a frame or a call,
except the one for AVX2. Instructions around the author's own, for each call, on the path without errors, read from the
machine code (one or two copies between registers not counted):

| | check | untag, address, length | tag the result | note for crashes | total |
|---|--:|--:|--:|--:|--:|
| `popcnt` with `asm`: `int64` to `int` | 2 | 1 | 2 | 2 | 7 |
| sum of doubles in `bytes`, SSE2 intrinsics | 6 | 3 | 0, stays in `xmm` | 2 | 11 |
| byte search in `bytes`, SSE2 intrinsics | 6 | 2 | 1 | 2 | 11 |

    (define (popcount n) \c:int{ long r; asm("popcnt %1, %0" : "=r"(r) : "r"(`n:int64) : "cc"); return r; })

- **AVX2** is not in every x86-64. Its function needs `__attribute__((target("avx2")))`, thus stands in a `host-declare`, and `__builtin_cpu_supports("avx2")` decides. Then gcc makes a call, and saves the registers in use.
- With `--whole`, a large program is compiled in several parts, and host code is then called, not inlined. That is so today, and is not changed here.

**What the author promises**, and nobody checks: (1) to return soon: nothing else runs on this processor, and a collection waits for all; else `define-host ... blocking`. (2) To keep no
pointer into `string`, `bytes` or `buffer`: the next collection moves them. (3) To make no Scheme objects and call no Scheme; for callbacks there is `define-host`. (4) That `asm` names
all it changes, and neither jumps out nor calls. (5) Not to leave by `longjmp`. (6) That `static` variables can stand several OS threads. (7) That the processor has the instructions.

*Later, perhaps*: `\asm:int{ popcnt `n:int64, `result }`, a tag of its own that finds the changed registers in the text.

## 6. What stays, and what is to be built

`(c "text" ...)` stays, for all forms. Both ways give the same record in the compiler; a test will compare the C code. The macros and the notation in one place:

| [HOST.md](HOST.md) today | with blocks |
|---|---|
| `(host-declare (c "#include <math.h>"))` | `(host-declare \c{ #include <math.h> })` |
| `(define-host (cube (x double)) double (c "x * x * x"))` | `(define-host (cube (x double)) double \c{ x * x * x })` |
| `(define-host-type file (c "FILE *") (release (c "fclose")))` | `(define-host-type file \c{FILE *} (release \c{fclose}))` |
| `(c "size_t n = 0;" "for (...) n += s[i] == b;" "return n;")` | the same lines without quotes, `\"` or `\\n` |
| `(define-host (pid) int (c "getpid()"))  ... (pid)` | `\c:int{getpid()}` where it is needed |

1. `src/infix.scm`: both readers of source (the core's and R7RS's) get it from there. The C of programs that do not use it stays the same, byte by byte.
2. The macro `host-code`. One thing in `host.scm` must change: the first host form of a program also makes a definition, which is only possible at top level.
3. **R7RS programs cannot use host code at all today.** `(tower host)` brings it, for both notations: names by scopes, `bytes` are bytevectors, and `string` is converted, as those of R7RS are not
   bytes. This is the largest part, and more than was asked; without it, only programs in the core language would profit.
4. `infix`, if wanted. For R7RS, `^ & | << >>` need a meaning: those of SRFI 151, a proposal.
5. **The REPL** can do all of it: it compiles host code as it does today, a fraction of a second for each input that contains some. There, gcc says `typed:4:12`, but cannot show the line. `eval` in a compiled program refuses host code, with a message.
6. `examples/`: `popcount`, sum and search, with tests; the programs of HOST.md rewritten.

## 7. Where the ideas are from

- M.-A. Bélanger, M. Feeley, *A Foreign Function Interface between Gambit Scheme and CPython*, Scheme Workshop 2022, section 3: backslash and backquote, the end at white space, a macro that decides the
  meaning, splices as parameters of a function made once. And *A Scheme Foreign Function Interface to JavaScript Based on an Infix Extension*, 2021, on which it builds, and which I have not read.
- Z. DeVito, J. Hegarty, A. Aiken, P. Hanrahan, J. Vitek, *Terra: A Multi-Stage Language for High-Performance Computing*, PLDI 2013: a typed low-level language inside of a dynamic one.
- `inline-c` for Haskell (F. Mazzoli and others, about 2015; from memory): `` [C.exp| double{ cos($(double x)) } |] `` has the types where we have them, for the result and each splice.
- Bigloo (M. Serrano): `(pragma::long "$1 + $2" a b)`, typed C in an expression. CHICKEN (F. Winkelmann; from memory): `#> ... <#`, C text known to the reader.
