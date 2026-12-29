# Side modules: a program in WebAssembly loads more of itself

**A design of 29 December 2026. Built so far: steps 1 and 2 of *Order*, for programs in R7RS (and `--gambit`).**

    tower-r7rs --wasm --with-modules program.scm -o program.wasm            # modules can be loaded into it
    tower-r7rs --wasm --base program.wasm module.scm -o module.wasm        # a module for it
    (import (only (tower core) %load-module))
    (for-each (lambda (run) (run)) (%load-module (string->utf8 "module.wasm")))

Today all is one file. A Gerbil program that uses HTML carries 51 modules of `:std`, on every page, whether it needs them or not. The aim:

    base.wasm            Tower's runtime, the library (gambit), Gerbil's runtime. Nothing of :std
    std/io/bio/reader.wasm, std/text/markup/html.wasm ...      one for each module, fetched when it is imported, and only once
    app.wasm             the program, a side module like the others

## What they share

| | who owns it | how a side module gets it |
|:--|:--|:--|
| memory, function table (export `funcref`) | the program, which exports them | imports |
| `limit`, `argc` and the other globals of the runtime | the program | imports of mutable globals |
| functions of the runtime (`$pause`, `$call-other`, `make-vector` ...) | the program, which exports all | imports; only those that it calls |
| static data | each module | the loader asks the program for a place (`$place`), and passes the address as imported globals |
| slots of the table | each module | `grow`; the first one is an imported global |
| symbols | the program's symbol table | the module's data has symbols of its own; `_load` looks each name up (`$link-symbol`) and takes the one that is there, else its own becomes the one for all. As `runtime/c/module.c` does. The address is kept in a global of the module |
| variables, so also the procedures of other modules and of the program | the symbol, as everywhere | a load from the symbol, and a call that knows nothing |

So a module does not depend on the addresses of any other, and is the same file for every program with the same interface: it can be compiled once, and cached by its hash.

A module that exports nothing to JavaScript but `_load` returns from it the closure of its top-level forms; the program calls that. So loading needs no
entry point of its own into the program.

**What an address that is not known when compiling costs.** Measured in node 22: a load through an imported immutable global, or through a
mutable global of one's own, takes the same time as one from a constant address (0.53 ns). A direct call of a function of another instance takes about
1 ns more than one of the own instance (which V8 could inline here).

**What a call through a variable costs.** `fib 32` in a module, a program in one file, both in node: direct 46 to 50 ms, through a variable 84 ms in one file
and 100 ms in a module. A loop that calls a small procedure through a variable: 11 ns a turn in one file, 15 ns into another instance.

## What a module may assume

The library is the program's, and the program keeps all of it: a module's compiler reads the same library and may inline its procedures, but calls those it
does not inline through their variables, as all else of the program and of other modules. Variables that the program assigns are in the interface, and the
module takes them as variables. Direct calls are inside of a module only.

## What the collector must know

The static data of a side module are roots, as those of the base are. The runtime keeps a table of them, `[address][bytes]`, and goes through it where it now goes through its own. Descriptions for backtraces stay outside of it. Each module
brings its own table of code, for backtraces and `$note` of functions; to find a function, the runtime looks for the module whose slots contain it.

## Loading

1. The program imports a module: `(load-module "std/text/markup/html")` in what Gerbil's compiler writes. (Not yet: today it is `%load-module`, above.)
2. If it is there already, nothing happens. If not, the loader fetches the file *and those it imports, which the build has written into a list*, all at once. The thread waits as for a promise; others run.
3. Each is instantiated, in the order of imports: place for data, slots, symbols, roots. Then its top-level forms run, as those of any program.
4. A module's top level registers it with Gerbil; Gerbil's own loader is not needed.

In a synchronous call from JavaScript nothing can wait: importing there is an error that says so. `tower --wasm --modules` can preload a list.

## What must hold

- **Direct calls inside of a module only.** A module that is loaded later can give a variable a new value, so no code may assume what a variable of another module holds. The base's own procedures are the exception, if they are in its list of constants.
- **The base and the modules belong together**: same version of the runtime, same options. The base has a hash of its interface; a module names the one it was compiled for, and is refused if they differ.
- **The base keeps what modules may ask for.** Without a list that is everything the library exports. A build that knows all modules gives the union of what they name (`--keep`), and the rest goes. Something missing is an error of the
  build, not of the running program.
- No memory for a module is given back. What is loaded stays.

## Order

1. A program and one side module by hand: memory, table, globals, data, symbols, one procedure called each way, an error in it with a backtrace, many collections while its constants are in use.
2. The compiler writes a module: `tower --wasm --module FILE --base base.wasm`; the base writes its interface.
3. Threads wait for a file that is fetched; lists of imports; node and the browser.
4. Gerbil: base with its runtime, each `:std` module by itself, `load-module`. The benchmark of the ECM as the test: the same output, sizes, times.
5. The union of names, `--keep`.
