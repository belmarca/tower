# What the REPL shows

The commands of the REPL, each with an example: from a macro to the machine code, and into a running program. Every example here is run by `make check`
(`tests/tutorial/run.py`), so what you see is what it prints. `...` stands for lines left out. This is R7RS, as `tower` starts it; `tower --core` has the same commands.

| | |
|---|---|
| [type](#typing) and edit | arrows, tab, control-R ... |
| [compile](#compile-all-or-one-procedure) all, or one procedure | `,compile` `,compile name ...` |
| [measure](#measure) | `,time e` `(time e)` `,bench e` `,profile e` |
| [see what becomes of it](#from-scheme-to-machine-code) | `,ir name` `,c name` `,cpp name` `,asm name` |
| [expand macros](#macros-step-by-step), once or step by step | `,m e` `,expand e` |
| [go step by step](#step-by-step-through-an-expression) | `,step e` `,step` `,next` `,go` |
| [stop, look, go on](#breakpoints-and-errors) | `,break` `,b` `,f n` `,return e` `,trace` |
| [look at values](#any-value) | `,d e` `,s name` |
| [change code that runs](#change-code-that-runs) | `(import (m))`, in the core language `(use "m.scm")` |
| [assembly](#assembly) of your own | `define-host` |

## Typing

At a terminal, an expression is edited as a whole, however many lines it has. Return ends it when it is complete, and else starts the next line, indented. The
parenthesis at the cursor and its partner are shown. The keys are those of GNU Readline and Emacs:

| | |
|---|---|
| left, right; home, end or control-A, control-E | move; with control or alt, or alt-B and alt-F, by words |
| up, down or control-P, control-N | to another line, and from the first or last one to older and newer expressions |
| tab | complete a name, a command, or a file in a string; if there are several, show them |
| control-R | search the history while you type; again: an older one; control-G: leave it |
| control-K, control-U, control-W, alt-D | delete to the end of the line, to its start, the word before, the word after |
| control-Y; control-_ | insert what was deleted; undo |
| alt-Return | a new line, though the expression is complete |
| control-L; control-C; control-D | clear the screen; forget what was typed; leave, if nothing is typed |

The history is kept in `~/.tower_history`, which only you can read; `TOWER_HISTORY` names another file. `TOWER_EDITOR=no` turns the editor off; without a terminal, or with
`TERM=dumb` as in Emacs, it is off.

## Compile all, or one procedure

What you type is evaluated by an interpreter. `,compile fib` makes machine code of `fib`; `,compile` of all that you have defined, and so these can call each other directly.

```repl tower
> (define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))
> (define (twice n) (* 2 (fib n)))
> (time (fib 20))
> ,compile fib
> (time (fib 20))
> ,compile twice
> (twice 10)
```

If you define a compiled procedure again, those compiled before may still call the old one, or contain it. The REPL says so. `,compile fib` compiles these again, too:

```repl
> (define (fib n) 100)
> (twice 10)
> ,compile fib
> (twice 10)
```

## Measure

`(time e)` is an expression with the value of `e`, for any place in a program (from `(tower time)`, if a program has imports). It writes to standard error. `,time e` is the same as a command.

```repl
> (define (squares n) (if (= n 0) '() (cons (* n n) (squares (- n 1)))))
> ,time (length (squares 1000))
> (+ 1 (time (apply + (squares 1000))))
```

The first run of anything is slow: neither the code nor the data are in the caches of the processor. So a single run of a few microseconds says little. `,bench e`
evaluates `e` for about a second. Here is what `,compile` brings:

```repl
> (define (fib n) (let loop ((n n) (a 0) (b 1)) (if (= n 0) a (loop (- n 1) b (+ a b)))))
> ,bench (fib 80)
> ,compile fib
> ,bench (fib 80)
```

`,profile e` says where the time goes, by procedure and by line: [DEBUGGING.md](DEBUGGING.md#profiles).

## From Scheme to machine code

```repl
> (define (count l) (if (pair? l) (+ 1 (count (cdr l))) 0))
> ,ir count
```

This is the intermediate language, [IR.md](IR.md). `.1` are numbers of variables. The C is made for readers, too; the names in capitals are macros, explained in `runtime/c/vm.h`:

```repl
> ,c count
```

`,cpp` shows what the C compiler gets, with these macros expanded. The long lines of the expansion are broken, nothing else is changed:

```repl
> ,cpp count
```

And what GCC makes of it, with its options for programs (`objdump` of the GNU binutils shows it):

```repl
> ,asm count
> ,q
```

## Macros, step by step

`,m` expands the macro call at the head once. `,expand` goes on until there is none, inside as well, and says where each macro was defined:

```repl tower
> (define-syntax swap! (syntax-rules () ((_ a b) (let ((t a)) (set! a b) (set! b t)))))
> ,m (swap! x y)
> ,expand (let loop ((i 0)) (unless (= i 3) (swap! t u) (loop (+ i 1))))
> ,q
```

In the second one, `t.2` is not the `t` of the program: the macro is hygienic.

## Step by step through an expression

`,step e` evaluates `e` and stops at the first call of a procedure of yours. Then `,step` goes to the next
expression, however small, into calls, too; `,next` to the next line, past calls; `,go` goes on to the end. We always stop *before* the expression that is shown; only when a call
returns, there is a stop after it, with its value. At each stop you are in the REPL, inside of the program: variables have their values, and any expression works.

```scheme shapes.scm
(define (area w h)
  (* w h))
(define (total l)
  (if (null? l)
      0
      (let ((a (area (car l) 2)))
        (+ a (total (cdr l))))))
```

```repl tower
> ,load "shapes.scm"
> ,step (total '(3 4))
1> ,step
1> ,next
1> l
1> ,step
1> ,step
1> ,step
1> (* 10 w)
1> ,next
1> ,next
1> ,b
1> ,go
> ,q
```

## Breakpoints and errors

```repl tower
> ,load "shapes.scm"
> ,break area
> (total '(3 4))
1> w
1> ,return 100
1> ,unbreak
1> ,go
> ,trace area
> (total '(3 4))
> ,untrace
> (total '(3 x))
1> ,f 1
1> (car l)
1> ,q
> ,q
```

`,return` lets the call at which we stopped, or a call of `error`, have this value. More, also for compiled programs and by lines of files: [DEBUGGING.md](DEBUGGING.md).

## Any value

```repl tower
> (define-record-type point (make-point x y) point? (x point-x) (y point-y))
> ,d (make-point 1 "two")
> (define (adder n) (lambda (x) (+ x n)))
> ,d (adder 5)
> ,s adder
> ,q
```

## Change code that runs

A library, in a file next to us:

```scheme greeting.sld
(define-library (greeting)
  (export greet)
  (import (scheme base))
  (begin (define (greet name) (string-append "Hello, " name))))
```

```repl tower
> (import (greeting))
> (define (welcome name) (string-append (greet name) "!"))
> ,compile welcome
> (welcome "Ada")
```

Now the file changes, as if by your editor:

```scheme greeting.sld
(define-library (greeting)
  (export greet)
  (import (scheme base))
  (begin (define (greet name) (string-append "Good evening, " name))))
```

Import it again:

```repl
> (import (greeting))
> (welcome "Ada")
> ,q
```

Libraries that import a changed one are loaded again with it, and threads that run call the new procedures: [R7RS.md](R7RS.md#the-repl-and-the-debugger). In the core language, `(use "file.scm")` does it: [MODULES.md](MODULES.md#in-the-repl).

## Assembly

There is no back end of our own for machine code; but host code is C, and there `asm` is allowed. The procedure is compiled at once. [HOST.md](HOST.md) says what the types mean.

```repl tower
> (import (tower host))
> (define-host (popcount (n int64)) int64
    (c "long r;"
       "asm(`popcnt %1, %0` : `=r`(r) : `r`(n) : `cc`);"
       "return r;"))
> (map popcount '(1 255 1023))
> ,q
```
