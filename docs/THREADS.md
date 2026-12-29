# Threads: who runs, when, and what is promised

**Language: Tower Scheme and core.** In Scheme it is the extension `(tower threads)`: programs without imports have it, others import it. `(srfi 18)` and
`(srfi 21)` always have to be imported, and pure R7RS (`--r7rs`) has them, too. [Which language?](LANGUAGES.md)

The threads of Tower are *green*: records of the language, started in a tenth of a microsecond, of which a program may have a hundred thousand. They run on
all processors at once. This page says what a program may rely on, how the scheduler achieves it, and what we took from Gambit, whose
threads (Marc Feeley, `lib/_thread.scm`; SRFI 18 and 21, 2001) are the model for behaviour. How waiting, interruptions and clean-up work
is in [RUNTIME.md](RUNTIME.md); the names are in [R7RS.md](R7RS.md).

## What is promised

1. **Nobody starves.** A thread that is ready runs after a finite time, whatever the others do: compute without end, yield, create new threads, or
   wake each other up. (Unless a program uses priorities: then this holds among threads of the same priority.)
2. **Threads that wait come first.** A thread that is woken goes before those that compute. It has a processor at once if one is idle; if all compute, the
   one that has computed for longest is stopped at its next test for space. In both cases that is some microseconds, not a time slice.
3. **But not always first.** Whoever is passed over by the class before it is owed as much time as that class has had, and gets it once this is a
   time slice of 5 ms. So a server that answers all the time leaves half of the processors to those that compute.
4. **Equal threads get equal time**, also if their number and that of the processors do not divide. This is measured, not proven: see the table.
5. **Time limits are not early**, and everything that waits can have one. A limit of 0 means: only if it need not wait.
6. **First come, first served**: who waits first for a mutex, a condition, a channel or the end of a thread is woken first. A mutex is handed over
   to the first in line, without being free in between.
7. **No wake-up is lost**, and nobody waits by turning in a loop. The explorer tries this under all orders of steps for small programs (`make check-schedules`).

What is not promised: the order in which threads on different processors run; that a thread stays on its processor; that a thread waiting inside a
callback from C is ever moved to another one.

## How

**Three classes.** WOKEN: waited for something that has come. FRESH: is new, or has yielded. SPENT: has used a whole time slice since it last waited.
Gambit says the same with numbers: a thread that blocks gets a `boost`, and loses it when its quantum is used up. Classes need no order
within a queue, and so no lock: each processor has a queue of its own for the first two, a ring from which others may steal. Spent threads are in one
queue for all, with a lock: a thread that runs for 5 ms does not notice 50 ns, and one queue is what makes equal threads equal.

**Ticks.** An OS thread counts milliseconds while there is something to do. What a turn costs is not measured by a clock, which would cost as much as the turn, but by
counting whose turn it is when a tick comes, as Unix always has done. Debts are kept in ticks, and decided about once in each. All other turns cost as much as taking
a thread from a queue.

**Who watches the clock?** An idle processor, if there is one, sleeps in the system until the first sleeper wakes up or a file is ready. If all are busy, the ticker
does that. It does not take the thread itself, but stops one of the processors.

**Balance.** A processor without work steals half of a queue. Two busy ones compare their queues once in a time slice, and one takes half of the difference: threads that only
yield never leave a queue empty, so nobody would steal, and those in the short queue would have more turns.

## In a page: the event loop

In WebAssembly, JavaScript gets a turn only when the program leaves to it. A program with js bodies leaves when all its threads
wait, and also after it has run for 8 ms (`wasm-breath` in `src/wasm-runtime.scm`) with threads that are ready: at the next
alarm, which a thread reaches by what it allocates and by its loops. It goes on by a task of the event loop, so a page is painted
while it renders, and input and timers come. The same thread goes on: the order of the threads and their time slices are as without
the turn. Not while JavaScript is on the stack, nor under
`(declare (not interrupts-enabled))`. A program that has made no thread yet, nor asked for `(current-thread)`, has none to set
aside and gets no turn: in Gambit mode, the first thread that is started or waited for makes one.

## Time limits

    (mutex-lock! m [seconds])                  #t, or #f if the time was over
    (wait-in! room m [seconds])                #t, or #f; m is ours again in both cases
    (thread-join t [seconds [otherwise]])      its value, or otherwise
    (channel-receive! c [seconds [otherwise]])
    (channel-send! c x [seconds])              #t, or #f: then x has not been sent
    (thread-receive [seconds [otherwise]])     what (thread-send t x) has sent to this thread
    (select clause ... ((timeout seconds) e ...))      (wait-for-input fd seconds)

The timer is a thread that sleeps, and has nothing to do but wake the other one early, as an interruption does. That one then tries again, and only the clock decides whether it is too late.
So a timer that is late itself does no harm, and an operation that can be done when the time is over is done.

## Priorities

`(srfi 21)`. A program that never sets one pays a comparison of a word in memory for each turn, which is always the same and in the same cache line as the tick.

As soon as one thread has a priority, **all** ready threads are in one heap: the highest priority first, on all processors, and among equals the one that has waited longest. Then these
hold instead of 2 to 4:

- When a thread is ready and a processor runs one with a lower priority, the lowest of those that run is stopped at its next test for space.
- A thread that holds a mutex has at least the priority of each thread that waits for it, and so on along the chain, for as long as they wait.
- Of several threads that wait for the same thing, the highest is woken first.
- Among equals: turns of one quantum. Those that were woken go first, by their `thread-priority-boost`, until they have had a time slice more than the others: so a boost
  makes nobody starve, unlike in Gambit.
- A thread of low priority may starve. That is what a priority means.

Work stealing and strict priorities do not go together: a processor knows its own queue, not that a more important thread waits in another. One could promise less (each processor
obeys priorities on its own), and keep the speed; but then an important thread can wait behind an unimportant one, which is what priorities are there to prevent. So a program with
priorities has one queue, as in Gambit, and pays with a lock for each turn; and the others have nothing to do with it.

Not covered: a thread waiting inside a callback from C can only go on on its processor, and does so in every second turn; inheritance goes through mutexes, not through channels or
`thread-join`, where nobody knows who will answer.

## SRFI 18

`(srfi 18)` is complete. The document leaves some things open; here:

- `thread-terminate!` runs the clean-up of the thread (`dynamic-wind`), then ends it; handlers of the program do not see it. It returns when that is done: so a clean-up that never
  ends keeps it waiting.
- A mutex whose owner has ended is `abandoned`: the next one who locks it has it, and gets an `abandoned-mutex-exception`.
- An exception that nobody handles is reported on the thread's `current-error-port` as well, or an error in a thread that nobody joins would go unnoticed.
- The mutexes and condition variables are not those of `(tower threads)`; the threads are.

## Measurements

[bench/threads](../bench/threads/README.md) measures latency, fairness and costs, for Tower, Gambit and Go. 27 December 2026, 16 processors; others were at work (load
14 to 16), so these are rough. Before: Tower with the scheduler that this one replaced. Gambit has one processor.

| | processors | before | now | Gambit |
|---|--:|--:|--:|--:|
| wake every ms while two threads for each processor compute: median, worst | 1 | 24, 70 ms | 0.045, 2.5 ms | 39 ms, - |
| the same | 4 | 19, 62 ms | 0.037, 2.4 ms | |
| an answer, while others compute: median, worst | 4 | 25, 92 ms | 0.004, 0.029 ms | (one processor) 0.021, 0.058 ms |
| equal threads that compute: least and most, % of the mean | 4 | 44 ... 153 | 99 ... 101 | (one processor) 99 ... 101 |
| 3000 threads that yield: least and most turns, % of the mean | 4 | 2 ... 320 | 94 ... 119 | (one processor) 100 ... 100 |

For this, some operations cost a little more on one processor (the least of 50 runs, before and now): a message there and back 166 and 176 ns, a condition variable 325 and
360, to create and join 97 and 110; a mutex the same.

## What we took from Gambit, and what is different

| | Gambit | Tower |
|---|---|---|
| who is first | effective priority: base, boost after blocking, inherited; then time | classes, then time; with priorities as Gambit |
| run queue | one, ordered (balanced tree); one for each processor in the SMP version | rings without locks, stolen from; one for those that compute; one heap with priorities |
| end of a turn | a heartbeat interrupts; quantum 20 ms | tick of 1 ms; time slice 5 ms, or earlier for one that was woken |
| waiting | each object has a queue with a lock; the thread is in it by itself | immutable state, compare-and-swap; the stack is saved first |
| mutex | handed to the first; states owned, not-owned, abandoned | the same |
| time limits | every operation, one queue of sleepers | the same |
| mailboxes | `thread-send`, `thread-receive`, a cursor with `thread-mailbox-next` | the first two, a channel for each thread; to choose among messages, `select` on several channels |
| thread groups, `thread-init!` | yes | no |
