# Regular expressions

    (include-library "regexp")

    (define date (regexp "(\\d+)-(\\d+)-(\\d+)"))
    (match-text (regexp-search date "on 2026-12-24") 1)          "2026"
    (regexp-replace date "on 2026-12-24" (lambda (m) (string-append (match-text m 3) "." (match-text m 2) ".")))      "on 24.12."

If the pattern is a constant, the compiler makes a procedure for it. If it is known only when the program runs, the same
code interprets it. In both cases the time is linear in the length of the text, for every pattern.

`include-library` puts `lib/regexp.scm` into the file, once; what is not used of it is dropped. So a program without
regular expressions does not have a byte or an instruction more. The form works in programs, modules, `tower run` and the REPL.

## The interface

| | |
|---|---|
| `(regexp pattern option ...)` | syntax. A regular expression, which is a procedure: `(rx text position)` is the first match from there on, or `#f` |
| `(regexp-search rx text [position])` | the same |
| `(regexp-matches rx text)` | a list of all matches, each where the one before ends; if that was empty, a character later |
| `(regexp-replace rx text new)` | `new` for each match: a string, just as it is, or a procedure of the match that returns one |
| `(regexp-split rx text)` | a list of what is between the matches |
| `(match-start m [n])` `(match-end m [n])` `(match-text m [n])` | of group n, counted from 1 by their `(`; or of the whole match. `#f` if the group took no part in it |

Positions are those of all strings: bytes. A match is a vector: the text, start and end, then start and end of each group.

Options, as quoted symbols: `'here`: match only where the search starts; `'any-case`: for ASCII letters; `'lines`: `^` and
`$` are also at the lines of the text; `'bytes`: `.` and sets are about bytes, for texts that are not UTF-8.

**Notation.** `. [a-z_] [^a-z] * + ? {n} {n,m} {n,} (...) (?:...) | ^ $ \d \s \w \D \S \W \b \B \n \t \r \f \v \xhh \x{hhhh}`; a `?`
behind a repetition makes it lazy; `\` before any other character that is no letter or digit is this character. In a string each `\` is written `\\`. `.` and
sets mean characters (`.`: all but newline), `\d \s \w \b` ASCII. `^` and `$` are the ends of the text, wherever the search starts. As in
Perl and Python, the first alternative that leads to a match wins, not the longest. There are no references to groups
(`\1`) and no looking around (`(?=...)`): nobody knows how to do them in linear time.

**Trees** are the other notation, to be composed by programs: `(regexp (list 'or name "->"))`. A string in a tree is only a text. The strings above
are translated into these:

    "text"  #\c  any  digit  space  word  start  end  word-edge  not-word-edge
    (seq x ...) (or x ...) (group x ...) (set item ...) (not-set item ...)      item: #\c "chars" (#\a #\z) digit space word
    (* x ...) (+ x ...) (? x ...) (repeat from to x ...)       to: a number or #f
    (*? x ...) (+? x ...) (?? x ...) (lazy-repeat from to x ...)

## How it works

A pattern becomes a nondeterministic automaton. We follow all its threads at once, best first, so each byte of the text is looked at once and the
first thread that arrives is the one that backtracking would find. What the threads do next depends only on the
places where they are and on the byte. So each list of places becomes a *state*: a few instructions that test the byte, move the positions that the threads carry, and go
to the next state. `%re-run`, 30 lines, interprets these instructions, and nothing else sees the text.

- A constant pattern: a macro makes all states, and `(specialized (%re-find 'automaton s i))` makes them code ([SPECIALIZE.md](SPECIALIZE.md)): a loop
  for each state, with the positions in variables. Where only one byte matters, `%find-byte` looks for it.
- Otherwise: each state is made when a text first needs it.

**What is bounded.** There can be exponentially many states: `(a|b)*a(a|b){12}` has more than 4096. The size of an automaton is
its number of instructions and of places in all its states.

- When we compile: above 3000 (`%re-largest-constant`), the pattern is treated like one known only at run time. The patterns we tried to provoke
  it with took 0.1 s more to compile.
- At run time: above 100000 (`%re-largest`) all states are forgotten, and made again as needed. At worst this happens
  all the time, and we follow the threads one by one, slowly but linearly: `(a|b)*a(a|b){12}c` takes 27 µs for a byte of random text, `(a|b)*a(a|b){300}c` 470 µs. Memory
  was 14 MB above that of an empty program, for any length of the text.
- A pattern with more than 20000 instructions, as `((a{100}){100}){100}`, is an error.

"Linear" is for one search. All matches together can take quadratic time, if each has to look at the rest of the text to find that something better does not come: `a.*b|a` in `aaaa...`.

**Threads** may use one regular expression at the same time. To make a state takes a mutex; to go through one that exists does not. A state is a
vector whose last element changes from `#f` to the finished instructions; a store publishes what it points to
(`STORE` in `vm.h`), so another processor sees either, and both are right.

## What it costs

@TABLE@

## Decisions

- *Automaton or backtracking.* Both were measured before (millions of instructions for all matches in the 4 MB; the text itself, 0.2, included):

  | | automaton, constant | backtracking, constant | automaton, at run time | backtracking, at run time |
  |---|---:|---:|---:|---:|
  | `ERROR` | 9 | 132 | 15 | 907 |
  | a date | 139 | 162 | 870 | 1381 |
  | `ERROR\|WARN\|timeout\|disk full` | 147 | 309 | 976 | |
  | `id=[0-9]+ .*full` | 38 | 188 | 211 | |

  So the guarantee costs nothing. (Backtracking is `examples/languages/regexp.scm`.)
- *First or longest.* Longest (POSIX) needs no order of threads, but is not what people know, and lazy repetition would mean nothing.
- *A regular expression is a procedure, a match a vector*, not records: the library is a part of each file that includes it, so each module would have record types of its own, and could
  not use those of another.
- *Included, not a module.* `specialize` looks only into the program itself. In the library proper, each program would pay for expanding it.
- *Not for R7RS programs.* Their compiler has no `specialize`, and their strings are not bytes but characters: each search would
  have to convert the text, and all positions. It would be another, slower matcher.

## Limits

- An error in a constant pattern shows the pattern, but not the line.
- If the body of a loop matches the empty string, as in `(a|b*)*`, its groups can be others than in Python, which goes around once more for it. The match is
  the same.
- `regexp` is syntax: write `(lambda (p) (regexp p))` where a procedure is needed.

Tests: `tests/regexp/`. `compare.py first count` compares random patterns with Python's `re`; @COUNT@ patterns with 8 texts each, both as constants and at run time, gave
no difference. `make check` does 40.
