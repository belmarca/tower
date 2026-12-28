# Continuations, handlers, dynamic state

`control.scm` has one small procedure for each thing that programs do with control flow; `run.py` counts the instructions of each, step by
step, in several Schemes. Nothing here is a goal: the kinds were taken from what real programs do (below), and they tell where instructions go.

    bench/control/run.py                              ours
    bench/control/run.py --system tower,chez,gambit   side by side; CHEZ and SCHEMEHEAPDIRS as Chez needs them
    bench/control/run.py --check                      only: is every answer that of expected.txt? A test, in `make check-programs`

| kind | what it stands for |
|---|---|
| loop-exit, loop-no-exit | `(call/cc (lambda (return) (for-each ... (return x)) #f))`: leave a loop early, or do not |
| loop-by-hand | the same written as a loop with two ends, without a continuation |
| recursion-exit | an exit out of a recursion that is not a loop |
| passed-on | the same, but the recursion is a global procedure, and gives `return` to itself |
| unknown-exit, unknown-no-exit | the procedure that calls `return` is given to one that the compiler does not know |
| capture | the receiver keeps the continuation, and returns |
| throw | the receiver calls it at once |
| nested-10 | a capture at each of 10 levels of a recursion, then the returns |
| generator-8 | a tree of 8 leaves, one leaf at a time: two stacks that take turns |
| threads-4-turns-10 | 4 threads made of continuations in a queue, 10 turns each |
| choices | choice points that are entered again: a search |
| guard | `guard`, and nothing is raised |
| guard-raise, guard-raise-else | something is raised, and a clause with a test takes it; or one with `#t` |
| guard-raise-again | no clause of the inner `guard` takes it, one of the outer does |
| handler-exit, handler-no-exit | `(call/cc (lambda (k) (with-exception-handler (lambda (e) (k ...)) thunk)))` |
| raise-continuable | a handler that returns |
| dynamic-wind, dynamic-wind-exit | without and with an exit through it |
| parameterize, parameterize-10 | one parameter, read once; or ten times, in a loop |
| parameter | a parameter is read that nobody has bound |
| clauses | a `case-lambda` with a variable of its own, that the compiler does not know, called with 1, 2 and 0 arguments |
| optional | `(lambda (x . more) (if (pair? more) (car more) ...))`, the same, with 1 and 2 |

Where they come from: all uses in `bench/real`, `lib`, `src`, `examples` and ecraven's programs.

- **`guard` is what programs use**: 9 times in the 12 programs of `bench/real`, never with `else`; these use `call/cc` twice. Our own library and compiler use `try` 17 times.
- **`call/cc` is nearly always an exit.** Of the 11 receivers that are written as a `lambda` in these programs (`puzzle`, `quicksort`, `maze`, `read0` twice, `minilang`
  twice, `ctak`, `fibc`, `compiler`, `specialize`), 9 only call their continuation, or give it to procedures that only call it, or to a handler that does. Two store it
  (`compiler`, `specialize`), and even they only leave with it.
- Continuations that are kept are in the debugger, which wants the frames, in `lib/explore.scm`, and in tests.
