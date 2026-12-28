# Two garbage collectors

There are two, and a program has the one that it was compiled for:

    tower prog.scm -o prog                      the copying collector: everything that is alive, each time
    tower --gc=generational prog.scm -o prog    the generational collector: mostly only what is new
    tower run --gc=generational prog.scm        also debug, profile, and the REPL: tower --gc=generational
    TOWER_GC=generational                       the same for all that is started from here: tests, projects, scripts

Both are parallel and stop the program ([RUNTIME.md](RUNTIME.md), "Collection"). They are the same file, `runtime/c/heap.c`, and
share nearly all of it.

| | copying | generational |
|---|---|---|
| looks at | all that is alive | what is new, and old objects that have been changed; now and then at all |
| a store of a pointer into an object | the store | the store and one more: a mark in a table |
| typical pause | grows with what is alive | grows with what is new and alive |
| longest pause | the same | the same: when everything is collected |
| memory at the peak | up to three times what is alive, and the copy | mostly less |
| `tower record`, `replay`, `explore` | yes | refused |

The measurements are below.

## How it works

**A generation is a set of blocks.** Each block has a flag, `old`. Processors allocate in new blocks, the collector copies into old ones.
Most collections condemn only the new blocks: what is reachable in them is copied, or, if it is large, its blocks become
old; then they are freed. A pointer into a block that is not condemned is left alone. That is the only
difference between the two kinds of collection.

**One collection is enough to be old.** So after a collection nothing is new. No old object points to a new one, and what was remembered about that can
be forgotten.

**A store marks a card.** Old objects can point to new ones only if somebody has changed them. Memory is divided into cards of 512 bytes, and `STORE`
in `vm.h` sets the byte that stands for the card, without asking what is stored, or where:

    shr $9, place;  and $(2^27 - 1), place;  movb $1, card(place)

The table is static, so its address is a constant, and the system gives memory only to the parts in use. Constants of the program are outside of the
heap. They share the byte of some card there, which does no harm.

**Any card can be read from its start.** The collector does not know where the first object of a card begins, and need not: every word says what it is, except raw data.
So strings, digits of large integers and boxes of flonums are copied to the other end of the block:

    [ objects with pointers  ->  |   free   |  <-  strings and other raw data ]

What remains are raw doubles in records ([FLONUMS.md](FLONUMS.md)). They are inside of an object with pointers, and a card can start among
them. When the collector scans the copy of such a record, it notes in a second table, for each card that starts there, how many words to skip.

**Blocks are filled over several collections.** A worker goes on with the block that it was copying into, else each collection would leave one for each
processor that is nearly empty.

**Several processors.** A mark is a byte of its own, written with one instruction: two processors that mark at the same time, also neighbouring cards,
do not disturb each other. So there is one table, not a list for each processor. No mark is lost to the collector either: it
runs only when all processors have stopped at a space test, and there is none between a store and its mark. The workers take the blocks one by one, and what they
find in marked cards they share like everything else.

## What needs no mark

- *Objects that are being filled*: they are new, as nothing can be collected in between. That includes closures that refer to each other, and are completed
  after all of them have been made (`closure-set!`): the compiler puts that directly behind the allocation, without a space test.
- *Global variables*: every collection looks at all of them, `STORE_ROOT`. The values of symbols that `make-symbol` has made are in the
  heap, so `set-symbol-value!` marks.
- *What is no pointer into the heap*: constants, and what the compiler knows to be a fixnum, a character or a boolean (`store-template` in src/backend-c.scm). Most stores of
  numerical programs are of this kind. GCC finds some more: sums, `(eq? a b)`. A flonum that is held as a double needs a mark only if it needs a box.
- *Raw doubles* in records and f64vectors.
- *Stacks.* A captured stack never changes: frames are copied out of it. So a deep stack is copied once, however long the program stays down there.

Everything else marks: pairs, vectors, records, `RECORD_CAS`, also in loops that the compiler makes from `do` (src/counted.scm), and in leaves and direct
functions, which are made of the same operations. `(declare (not safe))` leaves out tests, never marks. In low-level code, `store-value!` marks and `store!` does not:
`define-layout` takes the first for fields of type `value` ([LOWLEVEL.md](LOWLEVEL.md)). In C, change objects with `STORE`.

**Constants need marks**, too. Hardly any program changes one. So the collector looks if there is a mark among the constants of a module, and if so,
scans all of them, then and from now on, as there are strings among them.

## When everything is collected

New objects are collected when four times as much has been allocated as was found alive the last time, within the same bounds as for the other collector. What gets old after a collection of everything may take twice what survived it, less one round of new objects, and at least as much as such a round. When there is
no room for such a round any more, the next collection is of everything. So it is

- when an allocation finds no room, before that is an error, and always near the limit of memory: only a collection of everything can tell what is alive;
- sometimes if there are values of C that are to be released ([HOST.md](HOST.md)), as they may hold much more than our memory: after four times what is allowed in all has been allocated.

The pieces of old stacks that have been returned to are left out only then (`without_old_frames`).

## Nothing gets mixed

Code for one collector must not run with the other: without marks, objects would disappear. The generated C starts with `#define GENERATIONAL 1`; from that,
`bin/tower` knows which runtime it needs. The linker refuses to put together
what does not fit, in both directions, also without `bin/tower`: the main procedure and the modules have other names in C (`f__main` in vm.h, module.c). A running program that loads a
module compiled for the other one says so. Compiled modules of both kinds can be there at the same time (`.tower/` and `.tower/generational/`), and each has its own
archive of the library. The REPL and `tower run` load code into the compiler itself. So there are compilers that run with the generational collector,
`build/tower-compiler-generational` and `build/tower-r7rs-generational`; `bin/tower` has them made when they are first needed. They write the same C.

Recording and replaying have only the copying collector: `tower record --gc=generational` says so.

## How it is tested

`tests/generational/run.sh` runs the suites of the other collector, as they are, in a copy of our tree where everything is for this one; `make check` those with threads, `make check-long` all. With `-DCHECK_HEAP`
each collection first verifies for every word of every old object, and of every constant, that its card is marked if it points to something new. A store that the compiler gives no mark is verified at once.
`tests/threads/old.scm` changes old objects of all kinds, in every way there is, in several threads, and knows what each must hold.

