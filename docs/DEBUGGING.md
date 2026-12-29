# Looking at running programs

**Language: all**, with the same commands. [Which language?](LANGUAGES.md)

There is one place from which to look: the REPL, inside of the program. You get there by `bin/tower`, by
an error, control-C or a breakpoint; for a program in a file, by `tower debug prog.scm`. Nothing needs to be
prepared, and programs do not pay for what they do not use.

`,help` lists the commands.

## After an error

    > (define (average l) (let ((n (length l))) (/ (apply + l) n)))
    > (average '())
    error: /: division by zero: 0 0
      0 in average (typed:1): l = (), n = 0
    1> n
    0
    1> ,q

Expressions can use the variables of the selected frame; `,f 2` selects another one. `,return x`
makes the call to `error` return `x`, and the program goes on. Evaluated procedures have all of their
variables; compiled ones those that are still needed after the call.

`_ = 5` is a value that has no name in the program: the result of an inner expression, say, that waits for
the others. Large things of the library have a short form, here and where the REPL prints a result:
`#<table 5 entries>`, `#<mutex held by ann>`, `#<output-port stdout>`; and `"abc\0..."` ends with many zeros. `,d x` shows
all the fields of a record, and `write` and `print` do in programs.

A mistake in what you type, such as `(if)`, is only a message: nothing has run, so there is no new level.
Control-C stops what is running; at the prompt, it drops the line that you have begun.

Backtraces are the same without the debugger, in executables too, except for the values of some variables. A procedure
that has been inlined has its line as well, without variables: those are shown with the procedure around it. What
`define-record` makes, and small procedures of the library, have none.

Tail calls are proper, so procedures that made one are gone. There is one exception, which takes no space: the
last evaluated procedure that called a compiled one in tail position is shown.

## Traces and advice

    > (define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))
    > ,trace fact
    traced: (fact)
    > (fact 2)
    (fact 2)
    | (fact 1)
    | | (fact 0)
    | | = 1
    | = 1
    = 2
    2

Threads have an indentation of their own and, but for the main thread, their name or a number in
front. A traced procedure does not make proper tail calls, as its result has yet to be shown.

Traces are made of something more general, which you can use for your own ideas: *advice*, a
procedure that gets each call, and decides what to do with it. The first argument is the procedure as it was before.

    > (advise 'fact (lambda (fact n) (if (< n 0) (error "negative:" n) (fact n))))
    > (define calls 0)
    > (advise 'append (lambda (next . args) (set! calls (+ calls 1)) (apply next args)))
    > (unadvise 'fact)

If the procedure is defined again, it keeps its traces and advice.

## Breakpoints

    > (define (total l)
        (let ((sum 0))
          (for-each (lambda (x) (set! sum (+ sum (fact x)))) l)
          sum))
    > ,break total
    > (total '(1 2))
    stopped at a call of total
      0 in total (typed:2): l = (1 2)
    1> ,next
    stopped at typed:2, before (let ((sum 0)) (for-each (lambda ... ...) l) sum)
      0 in total (typed:2): l = (1 2)
    1> ,next
    stopped at typed:3, before (for-each (lambda (x) (set! sum ...)) l)
      0 in total (typed:2): l = (1 2), sum = 0
    1> ,step
    stopped at typed:3, before (set! sum (+ sum (fact x)))
      0 in lambda (typed:3): x = 1, l = (1 2), sum = 0
    1> ,step
    stopped at a call of fact
      0 in fact (typed:1): n = 1
    1> ,go
    3

| | |
|---|---|
| `,break f`          | stop when `f` is called; `,return x` then returns `x` instead of calling it |
| `,break prog.scm:12`, `,break 12` | stop at a line, of a global procedure whose source we have, or at the next line where an expression starts |
| `,break`, `,unbreak f`, `,unbreak` | show them; remove one, or all |
| `,go`               | go on |
| `,step`             | go on, and stop before the next expression, however small, also in the procedures of the program that are called; and after each such call, to show its value |
| `,next`             | go on, and stop before the next line of this procedure, or when it returns |

A program in a file is compiled and starts at once, so tell it before where to stop; or use control-C:

    $ tower debug -b main -b prog.scm:12 -t helper prog.scm argument ...

Once it has stopped, you can also define a procedure or another variable again, and go on: the rest of the
program calls the new one.

A thread can stop too. It waits until the main thread waits for something, then gets the REPL. `,q` ends the thread.

**How it works.** A breakpoint at a procedure is advice. Lines are more interesting: neither compiled code nor the
evaluator know about them. But we have the source. To run a procedure line by line, it is expanded again with a
call in front of each expression, and given to the evaluator. So only that procedure
gets slower, also in a compiled program. A call that is already in progress when a breakpoint is set does not notice,
nor does somebody who was given the procedure as a value before.

## Profiles

    $ cat work.scm
    (define (work n) (let loop ((i 0) (s 0)) (if (= i n) s (loop (+ i 1) (bitwise-xor s i)))))
    (define (both)
      (+ (work 30000)
         (work 10000)))
    (define (many n) (when (> n 0) (both) (many (- n 1))))
    (many 30000)
    $ tower profile work.scm

    657 samples

        own    all  procedure
      100.0%  100.0%  work (work.scm:1)
        0.0%  100.0%  %main
        0.0%  100.0%  both (work.scm:3)
        0.0%  100.0%  many (work.scm:5)

        own    all  line
      100.0%  100.0%  work.scm:1: (define (work n) (let loop ((i 0) (s 0)) (if (= i n) s (l...
        0.0%  100.0%  work.scm:5: (define (many n) (when (> n 0) (both) (many (- n 1))))
        0.0%  100.0%  work.scm:6: (many 30000)
        0.0%   74.8%  work.scm:3: (+ (work 30000)
        0.0%   25.1%  work.scm:4: (work 10000)))

*own* is the time spent in a procedure or line itself, *all* includes what it calls. `%main` is what is written at top level. Here `both` has been
inlined; it and its lines appear all the same. Small procedures of the library do not, if they were inlined.

`tower profile -o stacks prog.scm` writes one line for each stack, `outer (file:line);inner (file:line) count`.
That is what flamegraph.pl, inferno and speedscope read:

    $ tower profile -o stacks prog.scm && flamegraph.pl stacks > flame.svg

In the REPL, `,profile expression` shows the same report. Evaluated procedures have the line where they are
defined, not the lines inside; after `,compile`, those are there too.

`,time expression` says how long something takes, once; `,bench expression`, on average ([REPL.md](REPL.md#measure)). `(time expression)` does so anywhere in a program, on standard error, and gives the value: in R7RS
from `(tower time)`, which the REPL and files without imports have.

**How it works.** With each tick of processor time (4 ms on many systems, so give it a second or more), the stack is looked at,
at the next space test. A loop whose turns take about as long as a tick can be in step with it, which distorts the result. 
**It is not quite the code of `tower run`:** leaves ([DIRECT.md](DIRECT.md#leaves)) are off in what the profiler compiles, so that a procedure that is called shows up as itself. A small one that is called
often may therefore look dearer than it is without the profiler: before you make it faster, time the whole program. In the library and in modules compiled before, leaves are on, and
their time counts for the caller. Otherwise the code is the same; the tables that describe it have one more field, the
line. So a line that contains no call and no loop is not listed: its time belongs to the latest call before it, or to
the loop around it, or to where the procedure starts. The time of a small procedure that never tests for space belongs to its
caller, and that of the garbage collector to whoever ran next. In R7RS programs, only procedures and loops have lines.

## Modules

The variables of a [module](MODULES.md) can be used by the short name, if it is imported, or by the full one
(after `,break` and `,trace` the short name is enough if only one module has it):
`,break area`, `,trace shapes#side`, `tower debug -t shapes#side main.scm`. Expressions typed at a breakpoint mean what they mean
in the main program or the REPL, so there too it is `(shapes#side s)`. Files are named relative to the directory
of their module: `,break shapes.scm:14`; a longer path that ends with that is understood too.

- **`tower debug main.scm`** compiles the program and its modules as one, from source, so that all calls are seen,
  those within a module and those between modules.
- **In the REPL**, modules are compiled separately, and the table below applies to each: calls between two procedures of a
  module go there directly. The source of a module is read when you first ask for a line, or use `,step`.
- **`tower profile`** and `,profile` know the lines in modules. What was inlined from another module has the line
  of the call.

## What is not seen

Traces, advice and breakpoints reach the calls that go through the global variable. **Calls between
procedures that were compiled together do not**: they go to the procedure directly, or it was inlined, or turned
into a loop.

| where | which calls are seen |
|---|---|
| evaluated code: typed in the REPL, `,load` | all, also those of library procedures |
| in the REPL, a module | those from evaluated code, and from other modules if not inlined; of library procedures, none |
| after `,compile` | those from evaluated code; and of library procedures, if not inlined. Define a procedure again to see its calls by others |
| `tower debug prog.scm` | all calls of the program's procedures, but for those made by `define-record`; of library procedures, if not inlined |
| `tower run`, executables | none |
| within the library | never; so one can trace what the REPL itself uses |

Primitives such as `car`, `cons` and `+` are operations, not calls, wherever they are called by name; only their use as
values, as in `(map car l)`, is seen. `,trace` and `,break` tell you so.

Local procedures have no global variable. They can be seen in line by line mode only.

For all this to work, `tower debug` compiles calls of the program's procedures as calls of whatever the global variable
contains: nothing is inlined, and tail recursive procedures are not loops. That costs time. Of four benchmarks
measured, quicksort and nqueens take 15% longer, fib 60%, and sha256, which consists of tiny procedures, more than
5 times as long. `tower run` does not do that.
