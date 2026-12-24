# Recording, replaying, going back

    tower record prog.scm arg ...        run on one processor; writes prog.replay
    tower replay prog.replay             exactly the same run again
    tower debug --replay prog.replay     the same, and look at any time of it

    $ tower debug --replay back.replay
    error: cannot share 1 0
      0 in share (back.scm:21): divisor = 0, x = 1
    1> ,when divisor                      where did it get this value?
    1> ,back 2                            two steps earlier
    1> ,when (cart-total cart)            the last write to this field, long ago
    (cart-total cart) is still 4 here; it changes right after this:
    at time 38
      0 in add-item! (back.scm:6): cart = #<cart items: (pear apple) total: 4>, name = plum
    1> ,go                                on to the error again

## The idea

**A run has an exact clock.** Compiled code tests for space on entry to procedures and in
loops (RUNTIME.md). With `-DREPLAY`, each test that passes also decrements `vm.fuel`: one
instruction. The number of tests passed is the *time*. It names a point of the run exactly, and
does not depend on where objects are or when the collector runs: the runtime's own tests, whose
number does, are not counted, and a test repeated after a collection counts once. For the last, tests at
the start of a segment made only for a loop or a join do not count: the program gets there by a `goto`, without
that test, or by a restart. The compiler calls them `LABEL_POLL` in this build (`--replay-build`).

**A time slice is a number of tests**, not 5 ms. There is one processor, no ticker, and no OS thread
that waits for files: the processor itself calls `poll` between slices, and when all threads wait.

So everything a program does not determine is the result of a system call made at a time that it
does determine. The log is the sequence of these results, and nothing about thread switches, which
follow. Each event has the time since the one before, so that a replay notices at once if it is not the
same run; output is not kept, but a checksum of it is. Things that may happen but mostly do
not (a file is ready, a sleeper is due) are logged only when they happen, with the number of the
place. A control-C is the only thing that comes at an arbitrary time; the log says at which.

**Another seed, another run.** The lengths of the slices are pseudo-random, from 2^10 to 2^20
tests. The seed is in the log; `-s seed` chooses it. The same seed and the same input give the same run: trying
seeds is a cheap way to look for races (`check-schedules` is the thorough one).

**Going back is going forward again.** As there is a single OS thread, `fork` copies everything, mutable data
included, and costs only the pages that change afterwards. While replaying, the debugger
leaves copies of the process behind, at most 14, at equal distances which double when there are too many (or when
they could keep more than 512 MB). To go to a time, the last copy before it makes a copy of itself,
which runs forward. The process in which you look around is thrown away: what you do there does not
disturb the run. Output that was shown is not shown again.

**Where did it get this value?** Run again, and look at each test (first at the last 2 million
of them, then 8 times as many, then from the copy before).

- *A variable*: an activation of a procedure is known by its thread, its procedure, and the amount of
  stack below it. We stop at the first test at which the variable had its present value in it.
- *A field of a record, an element of a vector, car, cdr, a global variable*: we stop at the last test
  before the write. Objects move, but runs from the same copy are the same down to the addresses.
  So a first run notes what the collector does to all objects of the same size; from there we know
  backwards where the object was, and a second run watches it.

This needs collections to happen at the same tests, although looking pushes frames: an event that is
not about space never enters the collector.

## Commands of the debugger

`,go` to the error or the end; `,back n`, `,step n` in steps (tests in code of the program, not of
the library); `,to time`; `,when x`, `,when (point-x p)`, `(vector-ref v i)`, `(car l)`, `(cdr l)`.
All others as in the REPL. The debugger also stops where the program ends, or was interrupted: a loop
without end can be recorded, stopped with control-C, and looked at backwards.

## Rejected

- *Recording at which instruction a thread was interrupted*, as rr does, needs performance counters. Our clock
  is a counter in software; only the build that records pays for it.
- *Recording the order of thread switches*: with slices counted in tests there is nothing to record.
- *Identifying places by allocation pointer and stack pointer*, for free: loops that do neither look the
  same each time around, and it would forbid any difference in the heap.
- *Checkpoints inside of the language* (captured stacks): mutable data would need a log of all writes.
- *Counting in all builds*: one instruction in each loop.

## What is not covered

- Results of `define-host` functions are not recorded: they are called again. That is right for pure ones,
  wrong for those that ask the system.
- Files are not opened when replaying, and programs that are run (`%run-command`) are not run.
- R7RS programs; programs compiled to an executable. Only `tower record`.
- The program and compiler must be the same: the log has a checksum of the C code, and refuses another.
- Reads of a file that block without being announced (`poll` says a file on disk is always ready) stop all threads.
- `,when` for a variable captured by a closure finds where the frame got it, not where the closure was made. If the
  variable is also assigned, it finds the assignment. Writes of an equal value are not noticed.
- `,when` finds the test before the write, not the line.
- A recording that is killed (SIGKILL, no memory) has a log up to its last system call. The replay gets there, says that
  the log ends, and the debugger goes back from there (tried by hand).
- The clock does not depend on the heap, with one exception: code that looks at its own stack, as the one that prints
  the backtrace of an error, sees where the runtime has cut it. A log replayed by a build with blocks of 32 KB instead of
  the usual ones is right up to the error, at the same time, and then 6 tests off. In the same build this cannot happen.

## Several processors

Nothing here records a run on several processors. What it would take (not tried; the costs are guesses):

1. *A clock for each processor*, as now, and *time slices* that are its own count.
2. *The order of synchronizing operations.* All of them are few and go through the runtime or
   `%record-cas!`: compare-and-swap on a record, the queues of the scheduler (push, take, steal,
   overflow), sleepers, pending interruptions. For each object, the order in which processors came: a Lamport
   clock in a table of locks indexed by a hash of the object; the log of a processor gets an entry when the last
   access was not its own. Replay waits until it is its turn. The operation and its number must be one step, so
   each compare-and-swap would take a lock. Guess: 20 to 50 ns for each, 2 to 5 times the cost of a message
   through a channel, and nothing for code that only computes.
3. *An identity for objects* that does not change when they move: the address does not do. A number in the header,
   or the order of allocation for each processor.
4. *The collector*: when it stops the world depends on all processors. The tests at which each stopped must be
   logged, or be made not to matter, as here. With 3., it does not matter where objects go.
5. *Plain reads and writes of shared data* (a `set!` without a mutex) are the hard part. Their order is not visible to us.
   Either programs must be free of data races, which we would have to check (vector clocks at each access: guess,
   5 to 20 times slower), or each access to mutable data is logged as in 2 (guess: 3 to 10 times slower).
   Reads of the state of a mutex or channel are such accesses too, in our own library: a stale value makes the
   compare-and-swap fail, but in `ask!`, `thread-join` and others the read alone decides, so they must be marked.
6. On x86, a write can be delayed beyond a later read of the same processor. Replaying an order of operations cannot show that.

What rr does, and what we do here, is to give up parallelism: all threads on one processor, with switches at arbitrary points.
It finds races between tests for space, but not those inside of the runtime's own operations, such as a thread that runs
elsewhere while its processor is still leaving it. For these there is `check-schedules`, which has steps inside of them.

## Measured

CPU time in seconds of a whole run without the C compiler and without the time for an empty program,
the least of 2 or 3 interleaved runs, on a machine with a load of about 50 on 16 cores, so
the second digit means little. *run* is `tower run` with `TOWER_CORES=1`.

| program      | run  | record | replay | record / run | log, bytes |
|--------------|-----:|-------:|-------:|-------------:|-----------:|
| fib          | 4.75 | 5.32   | 5.33   | 1.12 | 143 |
| binary-trees | 0.48 | 0.57   | 0.59   | 1.18 | 153 |
| sieve        | 0.76 | 0.88   | 0.88   | 1.15 | 144 |
| nqueens      | 2.72 | 2.99   | 2.97   | 1.10 | 148 |
| quicksort    | 1.75 | 1.84   | 1.80   | 1.05 | 149 |
| word-count   | 3.88 | 4.19   | 4.31   | 1.08 | 148 |
| sha256       | 2.70 | 2.78   | 2.78   | 1.03 | 147 |

This compares one processor with one: a program that uses 16 loses the other 15 when it is recorded. An empty program
has a log of about 50 bytes; the test with threads, timeouts and the clock (`tests/replay/threads.scm`), about 400.

Memory: recording and replaying take what an ordinary run takes (binary-trees: 44 and 51 MB, ordinary 53).
The debugger at the end of the same run, with all its copies: 214 MB. While it follows an object back, it also notes
each move of an object of the same size: at most 256 MB, then it gives up and says so (not tested).

The C code generated for programs that are not recorded, and the machine code of the runtime for them, are
the same bytes as without all this.

## Tests

`make check-replay`. A program with threads, a race, `select` with timeouts, `sleep`, slow input and the clock
is recorded, then replayed 20 times: same output, same time of each event. A deadlock is searched from its first step on:
looking at each test must not change the run. A program with a race gives good and
bad results with different seeds, and the same one for the same log. A loop without end is interrupted and looked at.
`tests/replay/back.in` is a session with the debugger. All of it takes 25 s of CPU time and 70 MB.

The same tests pass with blocks of 32 KB, which means collections all the time, and `CHECK_HEAP`; the debugger's answers are the same.
They also pass with the address and undefined behaviour sanitizers in the runtime (not in the generated code), without a report.
