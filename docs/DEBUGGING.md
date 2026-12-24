# Looking at running programs

There is one place from which to look: the REPL, inside of the program. You get there by `bin/tower`, by
an error, control-C or a breakpoint; for a program in a file, by `tower debug prog.scm`. Nothing needs to be
prepared, and programs do not pay for what they do not use.

`,help` lists the commands.

## After an error

    > (define (average l) (let ((n (length l))) (/ (apply + l) n)))
    > (average '())
    error: /: bad argument: 0 0
      0 in average (typed:1): l = (), n = 0
    1> n
    0
    1> ,q

Expressions can use the variables of the selected frame; `,f 2` selects another one. `,return x`
makes the call to `error` return `x`, and the program goes on. Evaluated procedures have all of their
variables; compiled ones those that are still needed after the call.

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
    > (advise 'cons (lambda (next . args) (set! calls (+ calls 1)) (apply next args)))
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
    stopped at typed:2: (let ((sum 0)) (for-each (lambda ... ...) l) sum)
      0 in total (typed:2): l = (1 2)
    1> ,next
    stopped at typed:3: (for-each (lambda (x) (set! sum ...)) l)
      0 in total (typed:2): l = (1 2), sum = 0
    1> ,step
    stopped at a call of fact
      0 in fact (typed:1): n = 1
    1> ,go
    5

| | |
|---|---|
| `,break f`          | stop when `f` is called; `,return x` then returns `x` instead of calling it |
| `,break prog.scm:12`, `,break 12` | stop at a line, of a global procedure whose source we have, or at the next line where an expression starts |
| `,break`, `,unbreak f`, `,unbreak` | show them; remove one, or all |
| `,go`               | go on |
| `,step`             | go on to the next call of a procedure of the program. If you use it when stopped at a call, that procedure is run line by line |
| `,next`             | the same without stopping at calls: line by line, until the procedure returns |

A program in a file is compiled and starts at once, so tell it before where to stop; or use control-C:

    $ tower debug -b main -b prog.scm:12 -t helper prog.scm argument ...

Once it has stopped, you can also define a procedure again, and go on: the rest of the
program calls the new one.

A thread can stop too. It waits until the main thread waits for something, then gets the REPL. `,q` ends the thread.

**How it works.** A breakpoint at a procedure is advice. Lines are more interesting: neither compiled code nor the
evaluator know about them. But we have the source. To run a procedure line by line, it is expanded again with a
call in front of everything that starts on a new line, and given to the evaluator. So only that procedure
gets slower, also in a compiled program. A call that is already in progress when a breakpoint is set does not notice,
nor does somebody who was given the procedure as a value before.

## What is not seen

Traces, advice and breakpoints reach the calls that go through the global variable. **Calls between
procedures that were compiled together do not**: they go to the procedure directly, or it was inlined, or turned
into a loop.

| where | which calls are seen |
|---|---|
| evaluated code: typed in the REPL, `,load` | all, also those of library procedures |
| after `,compile` | those from evaluated code; and of library procedures, if not inlined. Define a procedure again to see its calls by others |
| `tower debug prog.scm` | all calls of the program's procedures, but for those made by `define-record`; of library procedures, if not inlined |
| `tower run`, executables | `tower run`: of library procedures, if not inlined. Executables: none |
| within the library | never; so one can trace what the REPL itself uses |

Local procedures have no global variable. They can be seen in line by line mode only.

For all this to work, `tower debug` compiles calls of the program's procedures as calls of whatever the global variable
contains: nothing is inlined, and tail recursive procedures are not loops. That costs time, between 10% and
60% in most of our benchmarks, but a factor of 5 in one that consists of tiny procedures (sha256). `tower run` does not
do that.
