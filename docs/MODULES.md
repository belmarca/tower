# Modules

A module is a file that says what it exports. Another file uses it:

    ;; shapes.scm                                  ;; main.scm
    (export area make-square with-square)          (use "shapes.scm")
    (define-record square side)                    (print (area (make-square 3)))
    (define (area s) (* (side s) (side s)))
    (define (side s) (square-side s))
    (define-macro (with-square s . body)
      `(let ((it (make-square ,s))) ,@body))

    $ tower main.scm -o main            # each module by itself, if it has changed; the library only once
    $ tower run main.scm                # the same modules, loaded into a process that has the library
    $ tower --whole main.scm -o main    # the whole program at once: a smaller executable, but a slow build

## The language

- `(export name ...)`: at top level, any number of times, variables and macros. A file without it is not a module:
  `include` it. `(export)` is a module used for its effects.
- `(module-name name)`: at the start of the file. Without it, the module has the name of its file, without extension.
- `(use "file" [name ...])`: at top level. The path is relative to the file, as with `include`. With names, only
  these are imported.
- Modules run before the file that uses them, once, in the order of the first `use`. They cannot use each other in
  circles.
- A file's own definitions win over imported names, and those over the library's. Importing one name from two modules
  is an error: say which names you want.
- A variable can be assigned from outside only if its module assigns it too. Others are constants, and may have been
  inlined.

**Full names.** The variable `side` of `shapes.scm` is really the global variable `shapes#side`, whether it is
exported or not. So modules cannot disturb each other, nor the library, and there is nothing to know about linking.
`export` and `use` only introduce short names. The full name can be written anywhere the module is loaded: in a
macro, in the REPL. It follows that two modules of a program cannot have the same name. For `a/util.scm` and `b/util.scm`, one says
`(module-name b-util)`; the error message tells you so.

**Macros** are exported like variables, and are as unhygienic as ever: what the expansion mentions is looked up where
the macro is used, except that names which the module defines or exports mean the module's, exported or not, whatever
the user defines, before or after:

    (define-macro (double-side s) `(* 2 (side ,s)))         ; side is that of shapes.scm

The compiler looks for these names in the quoted parts of the macro, and of the procedures that it calls. For a name that the macro
makes there is `own-name`: `(own-name side)` is the full name, `shapes#side`, whatever the module is called.

Only what looks like a **keyword** is left alone: a name that the macro compares with something, with `eq?`, `case`, `match`, `memq`,
`assq`..., or has in a variable. This macro may use the module's `circle`, and still finds the word in its operands:

    (define-macro (draw what . l) (case what ((circle) `(circle ,@l)) (else `(polygon ,what ,@l))))
    (draw circle 5)                                                     ; (shapes#circle 5)

This is a guess, and there is a way out if it is wrong. If a macro does not find its keyword, say because a procedure of
another file compares it, then compare it in the macro: `(if (eq? what 'circle) ...)`. If a user passes a variable `circle`
of their own to `draw`, and just its name, it is taken for the module's; with `(,(own-name circle) ,@l)` in the macro, the word `circle` is only a keyword, and else what the user wrote.

While it runs, a macro can call the procedures of its own module and of the library, but not those of other modules, which are not there
yet; `include` those.

A definition of the user wins over an imported macro of that name, from there on (see [LANGUAGE.md](LANGUAGE.md)).

**Low-level procedures** ([LOWLEVEL.md](LOWLEVEL.md)) are exported like variables. Others get the whole definition, as
of a macro.

**Exact numbers** ([NUMBERS.md](NUMBERS.md)): a module that starts with `(exact-numbers)` computes with integers of any size,
whatever the files do that use it, and they can use its results. In interfaces, numbers have the syntax of such files; a constant that
would be misread, like a symbol `1/2`, is written in another way.

**Host code** ([HOST.md](HOST.md)): host types are known in their own module only; other modules can pass the values
around. Compiled separately, each module is a C file of its own. In the whole program they share one, and with it all
names of C: do not define a C function `helper` in two modules.

The program means the same in all three modes, but for this, and for one thing: a program that assigns a variable of
the *library*, like `(set! condition->string ...)`, changes what the library itself calls, and what other modules call, only
if all is compiled together (`tower --whole`). The compiler warns. (`%uncaught`, which is there to be replaced, always works. `tower
debug` can trace and stop in all procedures: there, all calls look at the variable.)

A main program with `(hide-program)` at the start of a line is always compiled as a whole. The form says which variables code that
the program evaluates may see: those before it, but not those after it. When modules are linked, all of them can be found by name.
A program that must be whole for another reason can use the form for that.

## What is recorded

For `shapes.scm` the compiler writes, in the directory `.tower` next to it:

    shapes.c           the code, for people
    shapes.o           the same, compiled
    shapes.interface   what other modules need to know

For the main program, `main.scm`, there are three files `main.run*` from `tower run`, the last of them the shared object with all
modules in it, and three files `main.main*` from `tower main.scm`. So a program that has not changed starts without compiling anything,
not even the library's macros are read. (Always compiled again are main programs with host code or C options of
their own, those with warnings, so that you see them again, and R7RS programs.)

`.tower` is only a memory of earlier work: it can be deleted at any time, and what another version of Tower has left there is
ignored. It does not belong into version control.

If the environment variable `TOWER_CACHE` names a directory, everything goes there instead, for sources in places that
cannot be written. (So does the compiled library, if Tower's own `build/` cannot be written.) The file names then contain a hash of the source: `shapes-123456789.o`. Files are written elsewhere
and then renamed, so several compilers can work on the same modules: at worst they do the same work twice.
(But two that use different options at the same time each undo what the other did, and may give up. Give them different
caches.)

The interface is text, a few S-expressions: the *exports*, the *macros* with the procedures they call, already
expanded, the *primitives* made with `define-primitive`, and *items*: the module's definitions in the core language (`src/expand.scm`), as the optimizer left them,
but only as far as this is of use to others:

    (define shapes#area (lambda area (0:s) #f (prim * ...) #f))      small enough to be inlined: all of it
    (define shapes#draw (lambda draw (0:s 1:port) #f (global shapes#draw) #f))     otherwise its parameters. A body
                                                      that mentions itself is never inlined
    (define shapes#unit '1)                           a constant
    (define shapes#table (prim void))                 has a value, which never changes
    (set-global! shapes#count (prim void))            somebody assigns it

To compile a file that uses `shapes.scm`, these items are given to the optimizer *as if they were part of the
library*: this is what `tower run` has always done with the library itself. It inlines, specializes and checks numbers of
arguments, knowing nothing about modules. Procedures of the library that were not inlined are called directly, as in a whole
program: both compilations give them the same C names (`library-procedures` in `src/compile.scm`), and the linker
does the rest. Other variables are global variables, found through their symbols when the module is linked
(`runtime/c/module.c`): each access loads the address of the symbol first. The main program of an executable
does without that for its own variables: its symbols are linked first, so they are the ones that all others get.
(Except for names that occur in the library. The compiler knows them all, and makes sure of it when it compiles the library.)

An object is position independent and knows nothing of who uses it, so one serves both for executables (linked) and for
`tower run` and the REPL (in a shared object). An executable starts with the library and the runtime, compiled once
for each set of C options, when first needed, into `build/*.a`; its modules are linked to it when it starts, by the code
that links a module to a running system.

## When is a module compiled again?

The first line of an interface says what the module was made from: the version of the compiler (a hash of the compiler,
library and runtime, made by `make`), the C compiler and its options, a hash of each source file, of each file it takes in with
`include-string` and of each C header (those of the system excepted), and a hash of the interface of each module it uses. If one
of them is not what it was, it is compiled again. Times do not matter. The line also has a hash of the object, and is written last:
an object and an interface that two compilers have left there at the same time are not taken for a pair. The records of main
programs are of the same kind.

Comments and blanks may change, as long as everything stays on its line. For this there is a second hash of each file with Scheme, of the
data that the reader makes of it and their lines; it is needed only if the first one differs. (With `TOWER_CACHE`, whose
file names depend on the text, a new comment does cost a compilation.)

So a change that others cannot see, in the body of a larger procedure, recompiles one module and the main program. If the
interface changes, those that use the module follow, and so on.

There is no build file: whoever needs a module checks it, after the modules it uses, and has it compiled by another
process running the same compiler. That makes output reproducible without further effort: the compiler always starts from the
same state. Paths are relative to the module, so the same sources give the same bytes, in any directory and order.

## Introspection

Nothing is special. Descriptions of procedures and frames are found by code address, in the program or in one of its
modules. Procedures have their short names and positions like `shapes.scm:5`, relative to the directory of the
module. Separately compiled modules and main programs also contain the source of procedures, which `describe` shows, and for the profiler the line of each call. Traces,
breakpoints and profiles: [DEBUGGING.md](DEBUGGING.md).

## In the REPL

`(use "shapes.scm")` compiles the module if necessary and loads it. If a file has changed, saying it again loads the
new version, together with the modules that must follow; variables of a module that is loaded again start anew.

`(define (area s) ...)` defines a variable of the REPL, and what is typed from now on uses that. The module does not notice.
To replace the procedure of the module, `(define (shapes#area s) ...)`. The rule is the same as for definitions compiled
with `,compile`: *what was compiled together may keep using the old one*, because it calls it directly. So the other procedures of
`shapes.scm` do. Other modules use the new one, unless it was so small that it was inlined there. The REPL says so. For
your own definitions, `,compile` again brings all up to date; for modules, change the file and use it again.

## What it costs

CPU time, the minimum of 7 interleaved builds (Ryzen 6850U, gcc 16, `-O2`). `tests/modules/all` has a main program and 7
modules, all small:

| | `print` one line | `tests/modules/all` |
|---|---|---|
| whole program | 7.3 s | 9.2 s |
| `-s`, no module compiled yet | 0.28 s | 2.1 s |
| `-s`, one module changed, but not its interface | | 0.95 s |
| `-s`, an interface changed that others use | | 1.4 s |
| `-s`, nothing changed (the main program is always compiled) | | 0.75 s |
| `tower run` | 0.14 s | |
| size of the executable, whole and `-s` | 0.47 and 1.7 MB | 0.55 and 1.9 MB |

The very first `-s` compiles the library, which takes 41 s of CPU time; again after each change of Tower, and for other C
options.

Speed, on the programs of `bench/`: the time with `-s` divided by that of the whole program, CPU time on one core, the minimum of 9
interleaved runs.

| | | | | | |
|---|---|---|---|---|---|
| spectral-norm 0.89 | ack 0.92 | matmul 0.94 | mandelbrot 0.99 | nbody 1.00 | quicksort 1.00 |
| sha256 1.00 | sieve 1.01 | fannkuch 1.02 | bytecode 1.03 | fib 1.05 | closures 1.14 |
| word-count 1.17 | nqueens 1.20 | list-ops 1.26 | binary-trees 1.29 | | |

The mean is 1.05; in another series, on a busier machine, it was 1.03. Do not read much into one line: where code is placed
moves small programs by up to 20% ([PERFORMANCE.md](PERFORMANCE.md)), and nqueens was 1.01 in the other series, ack 1.07. The loop
of fib is the same in both executables, instruction by instruction.

These programs are single files, so this is the cost of a separate library. Part of it is the garbage collector:
each collection also scans the constants of the whole library, 340 KB instead of 90. With the same number of
collections, copying the same amount, closures spent about twice as long in them. Calls between modules cost more: a program whose
inner loops call small and recursive procedures of another module, and give a closure to one that loops, takes 1.18
times as long. Such a call, if it is not inlined, loads a global variable, checks that it is a procedure, and passes the
number of arguments, instead of jumping to a known address.
