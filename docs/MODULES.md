# Modules

A module is a file that says what it exports. Another file uses it:

    ;; shapes.scm                                  ;; main.scm
    (export area make-square with-square)          (use "shapes.scm")
    (define-record square side)                    (print (area (make-square 3)))
    (define (area s) (* (side s) (side s)))
    (define (side s) (square-side s))
    (define-macro (with-square s . body)
      `(let ((s (make-square ,s))) ,@body))

    $ tower main.scm -o main        # the whole program at once, as ever: the fastest code
    $ tower -s main.scm -o main     # each module by itself, and the library only once: the fastest build
    $ tower run main.scm            # the same modules, loaded into a process that has the library

The program means the same in all three.

## The language

- `(export name ...)`: at top level, any number of times, variables and macros. A file without it is not a module:
  `include` it. `(export)` is a module used for its effects.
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
macro, in the REPL. It follows that two modules of a program cannot have the same file name.

**Macros** are exported like variables, and are as unhygienic as ever: what the expansion mentions is looked up where
the macro is used. If that is not exported, write its full name: `` `(shapes#side ,s) ``. While it runs, a macro can call
the procedures of its own module and of the library, but not those of other modules, which are not there yet;
`include` those.

**Host code** ([HOST.md](HOST.md)): host types are known in their own module only; other modules can pass the values
around. Compiled separately, each module is a C file of its own. In the whole program they share one, and with it all
names of C.

## What is recorded

For `shapes.scm` the compiler writes, in the directory `.tower` next to it:

    shapes.c           the code, for people
    shapes.o           the same, compiled
    shapes.interface   what other modules need to know

The interface is text, a few S-expressions: the *exports*, the *macros* with the procedures they call, already
expanded, and *items*: the module's definitions in the core language (`src/expand.scm`), as the optimizer left them,
but only as far as this is of use to others:

    (define shapes#area (lambda area (s.1) #f (prim * ...) ...))     small enough to be inlined: all of it
    (define shapes#draw (lambda draw (s.1 port.2) #f (global shapes#draw) ...))    otherwise its parameters. A body
                                                      that mentions itself is never inlined
    (define shapes#unit '1)                           a constant
    (define shapes#table (prim void))                 has a value, which never changes
    (set-global! shapes#count (prim void))            somebody assigns it

To compile a file that uses `shapes.scm`, these items are given to the optimizer *as if they were part of the
library*: this is what `tower run` has always done with the library itself. It inlines, specializes and checks numbers of
arguments, knowing nothing about modules. What was not inlined is a global variable, found through its symbol when the module
is linked (`runtime/c/module.c`).

An object is position independent and knows nothing of who uses it, so one serves both for executables (linked) and for
`tower run` and the REPL (in a shared object). An executable starts with the library and the runtime, compiled once
into `build/*.a`; its modules are linked to it when it starts, by the code that links a module to a running system.

## When is a module compiled again?

The first line of an interface says what the module was made from: the version of the compiler (a hash of the compiler,
library and runtime, made by `make`), the C compiler and its options, a hash of each source file, and a hash of the interface
of each module it uses. If one of them is not what it was, it is compiled again. Times do not matter.

So a change that others cannot see, in the body of a larger procedure or in a comment, recompiles one module. If the
interface changes, those that use the module follow, and so on.

There is no build file: whoever needs a module checks it, after the modules it uses, and has it compiled by another
process running the same compiler. That makes output reproducible without further effort: the compiler always starts from the
same state. Paths are relative to the module, so the same sources give the same bytes, in any directory and order.

## Introspection

Nothing is special. Descriptions of procedures and frames are found by code address, in the program or in one of its
modules. Procedures have their short names and positions like `shapes.scm:5`, relative to the directory of the
module. Separately compiled modules also contain the source of procedures.
