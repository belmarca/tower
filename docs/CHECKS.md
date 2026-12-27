# No useless checks

What the compiler knows about the variables of a procedure, and which tests it therefore leaves out.

    (define (sum v) (let loop ((i 0) (s 0)) (if (< i (vector-length v)) (loop (+ i 1) (+ s (vector-ref v i))) s)))

`i` starts as a fixnum that is not negative. If it is less than the length of `v`, then it is a good index, and `i + 1` cannot
overflow, so in the next turn `i` is a fixnum that is not negative, too. None of this needs a test. What remains is `i < n`, and what
we do not know: the elements of `v`.

## Facts (src/facts.scm)

One walk over the IR of a procedure (`specialize-types` in `src/improve.scm`) carries what is known about each variable:

- its **type**;
- for a fixnum, its **range**: the least and the greatest value, as far as we know them;
- and which variables it is **less than**, or not greater than. The length of an object counts as a variable, one for each object, however
  often the program asks for it.

A test teaches both branches: `(%fx< i n)` gives `i < n` in one, `i >= n` in the other. If `i` is not greater than `n`, then `i = n` gives `i < n`
where it fails, so loops that end with `(= i n)` need no more tests than others. An operation that succeeds teaches, too: after
`(vector-ref v i)`, `i` is a good index for `v`.

Where paths join, only what is true on all of them remains. A loop starts with what is
known about its first values, and is walked again until the next turn knows as much. So that this ends soon, a bound that moves goes at
once to 0, or to a constant that the procedure compares with, as 10 in `(= i 10)`, then to the greatest length, and after that away. What a turn knows about variables of its own is forgotten when it jumps
back: they have other values in the next one.

This is sound because variables never change (assigned ones are cells, about whose contents we know nothing), and neither
does the length of an object. The elements may change at any time, by other threads, too: we know nothing about them.
Every range comes from a test that is made, or from what an operation gives. That a counter will take years to overflow is no
reason to leave out its test.

What is left out then:

| | |
|---|---|
| overflow | `%fx+` becomes `%wrap+`; `(%sum-fits? a b)` is `#t`, and the call for large integers disappears |
| index | `%vector-ref` becomes `%element`, `%byte-ref` becomes `%byte` |
| types | `%sum-fits?` of two fixnums becomes `%fx-sum-fits?`; `quotient` by something greater than 0 needs no test at all |
| comparisons | whose answer is known |

**Global variables.** Once a variable has a value, it always has one: nothing in the runtime takes it away. In an executable,
reading a variable of the program needs no test if no code that runs before its definition mentions it, directly or through the
procedures that it mentions (`find-early-reads!` in `src/optimize.scm`), and none finds variables by name, as `eval` does. In the REPL, in the
debugger and in modules the test stays: there, a definition can fail, and one goes on without it.

## Rejected

- **The range of a counter.** A loop variable that starts below 2^48 and changes by 1 could be given a range of 2^57, as leaving it takes
  years (branch `counters`). In R7RS the result after that must be a large integer, not an error.
- **Ranges as a pass of their own.** It would need the same walk, the same joins and loops, and types; and types need it.
- **Knowing that `(* i n) + j` is less than `(* n n)`**, as for matrices in one vector. It takes inequations with products; each index there is tested.
- **Two operations in one place**, `(usually S' S)`, for what follows. The versions differ in more than operations: where a test is decided, a
  whole branch disappears.

- **Reading the word of the polls as `volatile`** in place of `__atomic_load_n`, which for GCC may change all memory, so that loops could keep variables and lengths in registers.
  Tried on 27 December: puzzle 0.97 of the instructions, nqueens 0.99, matrix 0.99, fft, simplex, matmul, fannkuch 1.00, quicksort and sha256 1.01, sieve without tests 1.09. GCC does not move what is read behind a condition anyway.

## Which polls are needed (not started)

A poll asks two things with one comparison (`vm.h`): is there space, and does somebody want us to stop? What it costs on x86-64, from the
assembly of gcc -O2: 5 instructions at the start of a procedure or behind a return (address of `vm`, `sp - hp`, compare with memory,
branch); in a loop 4 for each turn if it takes space, 2 if not. The branch is never taken, and the word is in the first-level cache.

What must stay true: between two polls there is a bounded amount of work, and what is taken fits in the reserve of 1024 words. From that:

| poll | needed? |
|---|---|
| a loop without a known bound, each turn; a tiny one that takes no space, each fourth turn (tests/compiler/polls.py) | yes, one |
| ... its first turn, when the procedure has just polled | no; 2 or 4 instructions for each entry of a loop |
| a loop with a small known bound, or every turn of a loop that only counts | no; one before it, or one in n turns, is enough |
| start of a procedure that calls itself or others | one on each cycle of calls; those outside of all cycles only add bounded work, but the callers must count their space |
| start of a procedure whose caller has just polled, if the call is known | no, if the caller's poll asks for the space of both |
| behind a return, for more space than the popped frame | for space only: each call that did not poll since. If only the rare path pushes the larger frame, there |

Removing any of them moves the space it asked for to another poll, so this is a calculation over the whole program, as for direct functions
(`docs/DIRECT.md`), which have it already.

## Proposed, not built: a second body

What the walk above cannot see: `(+ s x)` calls `%exact+` for what is not a fixnum. The call returns to the same place as the usual
case, so what was known about all other variables has to hold there, too; and as `s` can be anything after it, each turn asks again.

> A procedure may have a second body, `usual`. Both do the same and use the same variables, but `usual` holds only as long as no
> rare call (`%exact+` and the like) has returned. Labels in it are its own. What follows a rare call in `usual` is general code: its
> gotos lead to labels of the general body, by name. So control passes from usual to general code there, and nowhere back. A back end may
> ignore `usual`.

    (proc label params rest? nfree body info [usual])

- *improve* runs the walk a second time, with one difference: a rare call ends the path for the facts. If the result is no better, there
  is no `usual`.
- *sweep* and *live*: a goto to a label of the general body uses whatever is live there. So the general body goes first.
- *back end*: starts with `usual`. Segments for returns from rare calls, and all they jump to, come from the general body. They are segments of
  their own today, and jump instead of repeating what follows.
- *direct* functions take `usual`: at a rare call they stop, as today.
- Whether a variable is held as a double must be the same in both, as they share it.
- *ir-check* verifies each body as today; that `usual` goes to the general body only behind a rare call; that label and number of
  arguments exist there; and that all variables that this code needs are bound. That both do the same, only random programs can show.

**Loops with needs** would add one way back. What a usual turn of a loop finds out about variables that the loop does not change is a list of
tests, as `(vector? v)`. They are made at the entry of the loop's segment. If they hold, the usual loop runs, else the general one. This
would take the place of doing the first turn separately (`peel`).

This is versioning by types, with a limit of two, and not decided: the owner has not chosen between removing tests ahead of time and at run time.
