# Regular expressions

**Language: core** only, so far; there is no `(tower regexp)` for Scheme programs yet. [Which language?](LANGUAGES.md)

    (include-library "regexp")

    (define date (regexp "(\\d+)-(\\d+)-(\\d+)"))
    (match-text (regexp-search date "on 2026-12-24") 1)          "2026"
    (regexp-replace date "on 2026-12-24" (lambda (m) (string-append (match-text m 3) "." (match-text m 2) ".")))      "on 24.12."

If the pattern is a constant, the compiler makes a procedure for it. If it is known only when the program runs, the same
code interprets it. In both cases the time is linear in the length of the text, for every pattern.

`include-library` puts `lib/regexp.scm` into the file, once; what is not used of it is dropped (not in the debugger and the REPL). So a program without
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
(`\1`), which cannot be done in linear time as far as anybody knows (matching with them is NP-hard), and no looking around (`(?=...)`), which is just not done here.

**Trees** are the other notation, to be composed by programs: `(regexp (list 'or name "->"))`. A string in a tree is only a text. The strings above
are translated into these:

    "text"  #\c  any  digit  space  word  start  end  word-edge  not-word-edge
    (seq x ...) (or x ...) (group x ...) (set item ...) (not-set item ...)      item: #\c "chars" (#\a #\z) digit space word
    (* x ...) (+ x ...) (? x ...) (repeat from to x ...)       to: a number or #f
    (*? x ...) (+? x ...) (?? x ...) (lazy-repeat from to x ...)

## How it works

A pattern becomes a nondeterministic automaton. We follow all its threads at once (Thompson 1968), best first (after Rob Pike's matcher), so each byte of the text is looked at once and the
first thread that arrives is the one that backtracking would find. What the threads do next depends only on the
places where they are and on the byte. So each list of places becomes a *state*: a few instructions that test the byte, move the positions that the threads carry, and go
to the next state. `%re-run`, 30 lines, interprets these instructions, and nothing else sees the text.

- A constant pattern: a macro makes all states, and `(specialized (%re-find 'automaton s i))` makes them code ([SPECIALIZE.md](SPECIALIZE.md)): a loop
  for each state, with the positions in variables. Where only one byte matters, `%find-byte` looks for it.
- Otherwise: each state is made when a text first needs it.

**What is bounded.** There can be exponentially many states: `(a|b)*a(a|b){12}` has more than 4096. The size of an automaton is
its number of instructions, plus the places in all its states, plus, for each jump to a state, the positions that it takes along.
That is what gcc's time grows with; the number of states says little.

- When we compile: above 2500 (`%re-largest-constant`), the pattern is treated as if it were known only at run time, without a message. The results are the
  same. What is below takes gcc 1 to 3 s in usual cases; the worst found, a word of 100
  letters, 11 s and 207 MB, on a busy machine: loops in loops are copied (one more copy for each loop around).
- At run time: above 100000 (`%re-largest`) all states are forgotten, and made again as needed. At worst this happens
  all the time, and we follow the threads one by one, slowly but linearly: `(a|b)*a(a|b){12}c` takes 28 µs for each byte of random
  text, `(a|b)*a(a|b){300}c` 550 µs. The whole program needed 17 MB for 20000 bytes and for 80000, an empty one 12.
- A pattern with more than 20000 instructions, as `((a{100}){100}){100}`, is an error.

"Linear" is for one search. All matches together can take quadratic time, if each has to look at the rest of the text to find that something better does not come: `a.*b|a` in `aaaa...`.

**Threads** may use one regular expression at the same time. To make a state takes a mutex; to go through one that exists does not. A state is a
vector whose last element changes from `#f` to the finished instructions; a store publishes what it points to
(`STORE` in `vm.h`), so another processor sees either, and both are right.

## What it costs

All matches in a log of 4 MB. Instructions for each byte of the text, and in brackets seconds of CPU time (`tests/regexp/bench.py`). *run time*: the pattern is
known only then. *backtrack*: the small matcher in `examples/languages`, for a constant pattern. pcre2: version 2 of PCRE as installed here, interpreting, and with its own compiler to machine code.

| | matches | constant | run time | backtrack | glibc | pcre2 | pcre2-jit |
|---|---:|---:|---:|---:|---:|---:|---:|
| a word: `ERROR` | 1076 | 2.2 (0.004) | 3.7 (0.004) | 33.0 (0.016) | 8.9 (0.005) | 1.4 (0.002) | 0.8 (0.000) |
| a date: `[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]` | 35650 | 30.1 (0.019) | 205.6 (0.099) | 40.4 (0.030) | 66.7 (0.046) | 95.0 (0.060) | 18.1 (0.012) |
| a date, with groups: `([0-9]+)-([0-9]+)-([0-9]+)` | 35650 | 31.7 (0.018) | 222.9 (0.073) | 81.3 (0.045) | 68.4 (0.047) | 132.2 (0.059) | 16.0 (0.006) |
| one of four words: `ERROR\|WARN\|timeout\|disk full` | 15143 | 37.5 (0.026) | 231.5 (0.168) | 77.2 (0.043) | 26.7 (0.020) | 55.0 (0.026) | 5.3 (0.008) |
| two things in a line: `id=[0-9]+ .*full` | 5939 | 9.2 (0.009) | 50.2 (0.039) | 46.9 (0.030) | 20.7 (0.015) | 21.7 (0.016) | 3.8 (0.003) |

In instructions, a constant pattern takes a quarter to a half of what glibc does, but 1.4 times as much for alternatives of words; and a quarter to 1.6 times what
PCRE2's interpreter does. The code that PCRE2 makes takes 1.7 to 7 times less than ours (a guess: because it looks at many bytes at once to find a start). A pattern
known only at run time takes 1.7 to 7 times as much as a constant one, and 0.4 to 9 times what glibc does.

The nasty one, `(a*)*b` in a million `a` and then `cb`: constant 0.010 s, run time 0.037, glibc 0.009. PCRE2 gives up ("match limit
exceeded") after 0.4 s, or 0.05 when compiled, from 1000 `a` on.

What it costs to build (`tests/regexp/cost.py`): CPU time and machine code beyond a program with a trivial procedure instead, which takes 0.12 s of Tower,
0.26 of gcc. On a busy machine; on a quiet one it should be less.

| | Tower, s | gcc, s | KB |
|---|---:|---:|---:|
| a word: `ERROR` | 0.02 | 0.59 | 5.8 |
| a date with groups: `([0-9]+)-([0-9]+)-([0-9]+)` | 0.04 | 0.82 | 9.2 |
| an address: `[a-z0-9._-]+@[a-z0-9.-]+[.][a-z]{2,4}` | 0.04 | 1.68 | 19.2 |
| ten words: `January\|February\|March\|April\|May\|June\|July\|August\|September\|October` | 0.16 | 2.19 | 22.5 |
| a URL with groups: `(https?)://([^/ ]+)(/[^ ?]*)?([?][^ ]*)?` | 0.17 | 2.81 | 35.4 |
| known only at run time | 0.05 | 6.94 | 135.4 |

So a pattern known only at run time costs once what several constants do: gcc compiles the parser and all that makes states. A second build without changes compiles nothing.

## Decisions

- *Automaton or backtracking.* Both were measured (millions of instructions for all matches in the 4 MB; the text itself, 0.2, included):

  | | automaton, constant | backtracking, constant | automaton, at run time | backtracking, at run time |
  |---|---:|---:|---:|---:|
  | `ERROR` | 9 | 132 | 15 | 907 |
  | a date | 120 | 162 | 872 | 1381 |
  | `ERROR\|WARN\|timeout\|disk full` | 150 | 309 | 976 | not measured |
  | `id=[0-9]+ .*full` | 37 | 188 | 212 | not measured |

  So the guarantee costs nothing. (Backtracking is `examples/languages/regexp.scm`.)
- *First or longest.* Longest (POSIX) needs no order of threads, but is not what people know, and lazy repetition would mean nothing.
- *A regular expression is a procedure, a match a vector*, not records: the library is a part of each file that includes it, so each module would have record types of its own, and could
  not use those of another.
- *Included, not a module.* `specialize` looks only into the program itself. In the library proper, each program would pay for expanding it.
- *Not for R7RS programs, so far.* Their strings are sequences of characters, one byte each or a vector, and positions count characters. So they
  need automata over code points instead of the bytes of UTF-8: ranges and `%re-cuts` up to #x10FFFF, and another way to read
  in `%re-run`. As nothing is specialized there, `regexp` would be a procedure of a library `(tower regexp)`. Not begun.

## Limits

- An error in a constant pattern shows the pattern, but not the line.
- If the body of a loop matches the empty string, as in `(a|b*)*`, its groups can be others than in Python, which goes around once more for it. The match is
  the same.
- `regexp` is syntax: write `(lambda (p) (regexp p))` where a procedure is needed.

Tests: `tests/regexp/`. `compare.py first count` compares random patterns with Python's `re`; 2438 patterns with 8 texts each, both as constants and at run time, gave
no difference. `make check` does 25.
