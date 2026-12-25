# Credits

Whose ideas Tower uses, and where. No code was copied for what is listed here.

## Host code in place ([INFIX.md](INFIX.md), a design)

- Marc-André Bélanger and Marc Feeley, *A Foreign Function Interface between Gambit Scheme and CPython*, Scheme Workshop 2022, and *A Scheme Foreign
  Function Interface to JavaScript Based on an Infix Extension*, 2021: a backslash switches the reader to another language and a backquote back to
  Scheme, white space ends an infix expression, a macro decides what the tree means, and spliced values become the parameters of a function made once.
- Gambit's reader of infix syntax (Marc Feeley and contributors; `lib/_io.scm`, `lib/_six/`): compared by size.
- Zachary DeVito, James Hegarty, Alex Aiken, Pat Hanrahan, Jan Vitek, *Terra: A Multi-Stage Language for High-Performance Computing*, PLDI 2013: a typed
  low-level language inside of a dynamic one.
- `inline-c` for Haskell (Francesco Mazzoli and others, about 2015; from memory): types written at the result and at each spliced value.
- Bigloo's `pragma` (Manuel Serrano), and CHICKEN's `#> ... <#` (Felix Winkelmann; from memory): C text in Scheme programs.
