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

Which one for what, with measurements: at the end.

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

**Constants need marks**, too. A collection looks at each page of 4 KB of them that has one, takes the mark away, and notes if something there refers to the heap: if so, a collection of
everything looks at the page again, else none does. (A constant may share its mark with a card of an old block. Then the mark stays until that card is scanned, a little later.) See "Constants" in
[RUNTIME.md](RUNTIME.md#collection).

## When everything is collected

New objects are collected when four times as much has been allocated as was found alive the last time, within the same bounds as for the other collector. What gets old after a collection of everything may take twice what survived it, less one round of new objects, and at least as much as such a round. When there is
no room for such a round any more, the next collection is of everything. So it is

- when an allocation finds no room, before that is an error, and always near the limit of memory: only a collection of everything can tell what is alive;
- sometimes if there are values of C that are to be released ([HOST.md](HOST.md)), as they may hold much more than our memory: after four times what is allowed in all has been allocated.

The pieces of old stacks that have been returned to are left out only then (`without_old_frames`).

## Nothing gets mixed

Code for one collector must not run with the other: without marks, objects would disappear. The generated C starts with `#define GENERATIONAL 1`; from that,
`bin/tower` knows which runtime it needs. The linker refuses to put together
what does not fit, in both directions, also without `bin/tower`: the main procedure and the modules have other names in C (`f__main` in vm.h, module.c). An object in `TOWER_STORE` has a
name that says for which collector it is, as the C of most parts is the same for both. A running program that loads a
module compiled for the other one says so. Compiled modules of both kinds can be there at the same time (`.tower/` and `.tower/generational/`, see [MODULES.md](MODULES.md#what-is-recorded)), and each has its own
archive of the library. The REPL and `tower run` load code into the compiler itself. So there are compilers that run with the generational collector,
`build/tower-compiler-generational` and `build/tower-r7rs-generational`; `bin/tower` has them made when they are first needed. They write the same C.

Recording and replaying have only the copying collector: `tower record --gc=generational` says so.

## How it is tested

`tests/generational/run.sh` runs the suites of the other collector, as they are, in a copy of our tree where everything is for this one; `make check` those with threads, `make check-long` all. With `-DCHECK_HEAP`
each collection first verifies for every word of every old object that its card is marked if it points to something new, and for every constant that refers to the heap that the collection will look at it. A store that the compiler gives no mark is verified at once.
`tests/threads/old.scm` changes old objects of all kinds, in every way there is, in several threads, and knows what each must hold; `tests/threads/constants.scm` does it with constants, for both collectors.

## Measurements

27 December 2026, on a machine with 16 cores that others were using: so this is processor time, the least of 3 to 5 runs by turns, with TOWER_CORES=1. Single programs differ by up to
15% only because their code lies elsewhere (`fib` and `sum1` never collect, or hardly). `bench/collectors.py` makes such tables; "copying → generational" in each column.

| | time, s | collector, s | copied, MB | median pause, ms | longest pause, ms | memory, MB |
|---|--:|--:|--:|--:|--:|--:|
| 100 MB of data that stay, a record replaced in every 16th step | 4.80 → 4.60 | 0.34 → 0.31 | 515 → 314 | 65 → 3 | 81 → 63 | 436 → 236 |
| 300 MB, the same | 5.07 → 5.27 | 0.54 → 0.72 | 784 → 844 | 76 → 5 | 226 → 204 | 1232 → 668 |
| 300 MB, one replaced in every 1000th step | 5.61 → 5.56 | 0.65 → 0.41 | 784 → 438 | 79 → 0.4 | 300 → 77 | 1230 → 350 |
| ecraven's set, 56 programs | 143.7 → 142.4 | 11.2 → 11.8 | 35161 → 11940 | | | |
| bench/real, 12 programs | 4.8 → 5.0 | 0.4 → 0.2 | 999 → 166 | | | |

(The first three: `bench/live-data.scm`.) Geometric means of the ratios of time: 0.99 in ecraven's set, 1.04 in bench/real; there the program itself executes 0.75% more instructions, and with the collector 1.8% fewer
in all. In bench/control 21 of 23 rows have the same number of instructions; two with threads and generators have 2% more.

*What the marks cost*: nothing in most programs. The worst are loops that do little else than store into vectors, if the compiler cannot know that what they store is no pointer: fannkuch 25% more instructions, bytecode 9%, quicksort 9%.

*Where it wins*: graphs 3.73 → 2.02 s, compiler 2.09 → 1.72 s: much data that stays, much that dies at once.

*Where it loses*: paraffins 5.72 → 7.96 s, list-ops 0.44 → 0.64 s, earley 1.81 → 2.09 s. Their data live just long enough to become old, and then die: they are copied once and then found dead only by a collection of everything.

*What it does not do*: make the longest pause short. A collection of everything stops the program as long as the other collector does; it is only rare (3 of 58, 4 of 71, 3 of 65 above). Against that only marking a bit at a time would help.

*Programs with little data* need 2 to 20 MB more memory.

*The compiler, compiled for each*, writes itself: 2.76 → 2.65 s, 508 → 244 MB copied, 301 → 215 MB of heap.

Not measured: 1000 MB of data that stay, and mperm of ecraven's set, which needs more than 1000 MB of heap with either collector: we had 1450 MB for a program.

## Which one for what

- **Copying**: programs that compute and end; whatever is measured by its total time; programs with little data. In total it is as fast, its bad cases need no
  explanation (much data that stay), it can record and replay, and no store costs more. It is the default.
- **Generational**: programs that go on and answer somebody, with 50 MB or more of data that stay: servers, editors, a REPL with much loaded, games. Pauses that are felt become ones that are not, but for a rare one, and the memory at the peak is about half.
