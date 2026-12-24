# Checking and replaying concurrent programs

Stress tests find a race if it happens. Two other ways are described here:

- **Exploration** (`tower explore`): run a small program under *all* schedules of its threads, one after the other,
  and show the first one that goes wrong, step by step.
- **Replay** (`tower record`, `tower replay`): write down what was not deterministic in a run of an ordinary program, and do
  exactly the same run again, in the debugger, also backwards.

## 1. Exploration

    (check-schedules
      (lambda ()
        (let* ((count 0) (work (lambda () (set! count (+ count 1)))) (t (spawn work)))
          (work) (thread-join t) count))
      'expect (lambda (n) (= n 2)))

    $ bin/tower explore count.scm
    BAD SCHEDULE, found in run 6 (0 ms): wrong result: 1
      main:
        sets thread 1.resume: #f -> <procedure lambda>   (spawn, lib/threads.scm:52)
        reads count: 0   (work, count.scm:3)
      a processor for thread 1:
        reads thread 1.resume: <procedure lambda>   (count.scm:3)
        swaps thread 1.resume: <procedure lambda> -> #f   (count.scm:3)
      thread 1:
        reads count: 0   (work, count.scm:3)
        sets count: 0 -> 1   (work, count.scm:3)
        ...
      main:
        sets count: 1   (work, count.scm:3)
        ...
    to repeat it: 'schedule '((0 3) (1 13) (0 14))

A schedule is bad if the result is not as expected, if a thread ends with an error, if at the end somebody still waits (a
deadlock or a lost wake-up), if a thread waits in a loop for something that never comes, or if the runtime notices that a
thread was made ready twice. The options are listed in `lib/explore.scm`. `check-schedules` returns `#t`, or a string that
says what went wrong.

The procedure must create everything that it changes, and must do the same thing each time except for the schedule. If it
does not, that is noticed in most cases, and reported.

### What a step is

The real library and the real C of `scheduler.c` run, not a model of them. They are compiled in another way:

- `src/steps.scm` announces accesses to shared data: `(%step operation object field old)` is called before each. In
  `lib/threads.scm` and `lib/interrupt.scm` these are the fields of records and `%record-cas!`. In the program itself they are
  also the elements of vectors, global variables that are assigned, and local variables that are assigned and captured.
- `runtime/c/explore.h` does the same for C. `STEP` works like the test for space at the start of a segment: it saves the
  arguments in a frame, calls the explorer, and starts the segment again later. `NEXT_STEP` cuts a segment in two, so that
  something can happen between reading `resume` and swapping it. Without `-DEXPLORE` all of this expands to nothing.

There is one OS thread. The explorer (`lib/explore.scm`, in the language itself) is called before each step, on the stack of
whoever makes it. It captures that stack, which costs nothing, and jumps into another one.

### What happens inside a primitive

The things that are explored are not threads but processors. After `%suspend` has saved the stack of a thread, a second
processor can run it while the first is still on its way to `%schedule`. Several of our races were of this kind. So the unit is a *context*: a processor with the thread it runs, which is no more when it gets to
`%schedule`. For each thread that is made ready there is a new context, whose first steps are those of `rt_schedule` after it
has found that thread. A thread in transition thus has two contexts, "main, on the way out" and "a processor for main".

This also removes blocking from the picture: a thread that waits is a context that has ended, and `%ready!` creates one.
Nothing is ever "disabled", with one exception below, which keeps the search simple. As there is a processor for every ready
thread, all that a smaller number of processors can do is included: a thread that waits in a queue is a context that is not
chosen for a while. What is lost is the order of the queue, which is no promise anyway.

Other events:

- **Interruptions.** A thread may notice what is in its `pending` field at any space test, so each step of a running
  thread with something pending has two alternatives: to notice it, or not yet. We count on it only if `%poke` or the
  thread's own look at the field has asked for a test to fail: then it notices before it waits. Every step of a
  thread therefore *reads* `pending`, as far as dependence is concerned. A processor says that it runs a thread, then looks
  at `pending`; `thread-interrupt!` writes `pending`, then looks who runs. These are four steps, tried in all orders.
- **Held back.** Between `%hold!` and `%let-go!`, and while others may already run the thread, there are no interruptions. If
  one is asked for meanwhile, the worst is assumed: a space test has failed in vain, and only `%let-go!` can bring it back.
  To wait, or to end, with a section still open is reported.
- **Signals.** With `'signal f`, any thread that runs may call `(f)` at any step, once.
- **Time slices** can end anywhere, but to those who do not hold interruptions back that only means that they go on later.
  With `'ticks n`, up to n times a thread goes back to the queue at any step, so that this is checked too.
- **Time.** `%clock` gives a time that moves only when a timer ends. The timer of a sleeping thread is a context of its own, so it
  may end at once, or after everything else. Timers can end in any order: a real thread can always be woken late.
- **Loops that wait** (`%spin`) would make schedules without end. Such a loop goes on only when another
  context has changed something that it has looked at since it was there the last time. If that never happens, it is an error.
- **`%any`**, the operation that `select` tries first, is a choice: all are tried.

### Not all of them: the reduction

Two steps depend on each other if they are about the same place and one changes it. Schedules that differ only in the order
of independent steps end in the same state. We use the *source sets* of Abdulla, Aronis, Jonsson and Sagonas (POPL 2014)
with sleep sets: run once; for any two dependent steps that nothing else orders, go back to the first and try somebody who
can bring the other one forward. All that is kept between runs is the current path of the tree, some hundred nodes. Each
run starts from the beginning, since undoing changes would be harder than repeating some fifty microseconds of work.

Which steps happened before which others is known from vector clocks, of one entry per context.

Schedules with few preemptions come first: 0, then 1, then 2, then without a limit, as most bugs need one or two (Musuvathi and
Qadeer, PLDI 2007), and their traces are the easiest to read. With a limit, sleep sets are not used, and for each race we also
go back to the last place where switching was free (Coons, Musuvathi, McKinley, OOPSLA 2013).
If a limit has excluded nothing, that was all.

That nothing is lost is tested in `tests/schedules/reduction.scm`: random programs are run under really all schedules and
then with the reduction. The sets of possible results must be equal.

### What is not covered

- **Weak memory.** Steps happen one after the other, in one order for all. A real processor may delay a store beyond a later
  load, also on x86. A bug that needs this is not found.
- **Below the steps.** The queues of the processors, stealing, going to sleep and waking up (`idle_lock`, `wake_somebody`),
  `poll.c` and the collector are not explored: `%ready!` puts the thread in a bag. A lost wake-up of an OS *processor* is not found;
  that of a thread is.
- **The rest of the library** (output, hash tables...) runs as a single step, and lists are taken as immutable: if a program shares
  a table without a mutex, or uses `set-car!` on shared data, nothing is said.
- **Places without a space test.** We may interrupt a thread at every step, a compiled program only at a test. So a report
  could show something that this compiler's code never does; but no code should rely on that.
- Threads that wait for files, callbacks from C, and the report of a deadlock by the runtime.
- A loop without any step runs for ever; if it allocates, it ends at 512 MB, the limit of the heap in this mode.

### Alternatives

- *A model of the scheduler, written in the language.* No change of the C code, but it checks the model. The first two bugs in the
  table below are two lines of C.
- *Switching anywhere, on real OS threads,* by a debugger or with random delays: finds races below our steps, but every
  run costs milliseconds instead of microseconds, and there is no end that proves something.
- *Undoing changes instead of starting again.* Saves work for long programs; ours have fifty steps.
- *Remembering states already seen* (instead of the order of steps): needs a hash of everything reachable, stacks included.

### Results

`tests/schedules/operations.scm` calls each operation of the two files from two or three threads. `tests/schedules/run.sh` runs it
in `make check`, then puts old bugs back into a copy of the source and looks if they are found (with `-f`, all of these):

| bug put back | file | found in run | after |
|---|---|---|---|
| a request that came while the thread was `leaving` is forgotten (*) | scheduler.c | 55 | 10 ms |
| a thread that is woken does not look at `pending` | scheduler.c | 1 | 184 ms |
| the time slice of a thread that is `leaving` can end | scheduler.c | 243 | 19 ms |
| a thread that waits does not look at `pending` | threads.scm | 13 | 1 ms |
| `select` starts its timer before its stack is saved | threads.scm | 23 | 1 ms |
| `select` leaves an offer made after the choice | threads.scm | 8 | < 1 ms |
| a new thread can be interrupted before it has its handlers | threads.scm | 1 | < 1 ms |
| `wait-in!` releases the mutex twice (*) | threads.scm | 23 | 7 ms |
| an interruption overwrites a value that was just given (*) | interrupt.scm | 19 | 7 ms |

The time is that of the search, on a busy machine; to compile the test takes much longer. Most checks were written knowing
these bugs, so this shows that such bugs are found, not that all are.

(*) These were in the library when we began to explore the new `thread-interrupt!`, and the stress tests had not found them:

- The forgotten request and the overwritten value were seen in the code, and shown with an ordinary program. The
  exploration then found both without help.
- That `wait-in!` releases the mutex twice was found by the exploration. It was not tried with real processors.
- An error that ended a sender, just after it had taken a receiver out of the queue, left the receiver asleep forever.
  Suspected from the code, found by the exploration. With real processors: 3 of 20000 times on 16 cores, never on 1, 2 or 4.
  This led to `%hold!` and `%let-go!`, see RUNTIME.md.
- A second error for a thread whose handler was running ended the whole program. Found by the exploration, while looking
  for something else; easy to show with real processors.

`tests/schedules/channels.scm` does not depend on what we thought of: random programs of 2 or 3 threads that send, receive,
select and close are compared with a small model of channels in which each operation happens at once. With the library before that change, 440 programs gave no
result that the model does not allow; 269 of them were run under all schedules, the others under the first 2000.

