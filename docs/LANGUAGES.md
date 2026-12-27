# Which language?

Tower compiles two languages. One of them has extensions, so three names occur in these documents, always with the same meaning:

| | what it is | how to get it |
|---|---|---|
| **R7RS** | standard Scheme, R7RS-small, and nothing else | the default. `--r7rs`: to the letter, see below |
| **Tower extensions** | libraries for R7RS programs that the standard does not have: `(tower threads)`, `(tower declare)` ... | `(import (tower ...))`, in an R7RS program |
| **core** | another, smaller language, in which Tower itself is written. Like Scheme, but *not* Scheme | `--core` |

If you write programs, you want R7RS, with extensions where you need them. The core is for people who work on Tower, or who want what only the core has
so far (last table). The REPL says in its last line which one it reads: `Scheme R7RS`, blue, or `core language`, yellow.

## The same text, two languages

```scheme which.scm
(display (list (/ 1 2) (string-length "é")))
(newline)
```

```sh
$ tower run which.scm
(1/2 1)
$ tower run --core which.scm
(0.5 2)
```

| | R7RS | core |
|---|---|---|
| `(/ 1 2)` | `1/2` | `0.5` |
| integers | of any size | 61 bits; more is an error, unless the file starts with `(exact-numbers)` |
| complex numbers | yes | no: `(sqrt -4)` is `+nan.0` |
| strings | characters | bytes, in UTF-8 |
| macros | `define-syntax`, hygienic; procedures as macros: `(tower syntax)` | `define-macro`, not hygienic |
| records | `define-record-type` | `define-record` |
| several files | `define-library`, `import` | `(export ...)`, `(use "file.scm")` |
| printing | `display`, `write`, `newline` | these, and `print` |
| hash tables, threads | from libraries: `(srfi 69)`, `(tower threads)` | always there |

## Tower extensions to R7RS

A program that uses one of these is not portable. Nothing else about it changes: what it does not import, it does not have.

| | gives | |
|---|---|---|
| `(tower threads)` | green threads on all cores, channels, mutexes, futures | [R7RS](R7RS.md#tower-threads) |
| `(tower declare)` | `(declare (not safe))`, `assume`, `the` | [HINTS](HINTS.md) |
| `(tower syntax)` | macros that are procedures: `syntax-case` and more | [R7RS](R7RS.md#tower-syntax) |
| `(tower host)` | C in the program, and calls from C | [HOST](HOST.md) |
| `(tower time)` | `(time e)` | [REPL](REPL.md#measure) |
| `(tower schedules)` | checks under all schedules, with `tower explore` | [REPLAY](REPLAY.md) |
| `(tower specialize)` | the names only: nothing is specialized in R7RS programs yet | [SPECIALIZE](SPECIALIZE.md) |
| `(only (tower core) name ...)` | single procedures of the core, with its strings of bytes; they may change | [R7RS](R7RS.md#tower-core) |

The SRFIs that we have, `(srfi 1)` and others, are not ours but [common property](R7RS.md#srfis) of many Schemes.

**Without any import**, a program, like the REPL, has all standard libraries, and of the extensions `(tower declare)` and `(tower time)`. A program with an
`import` has exactly what it imports.

## `--r7rs`: to the letter

There is one place where the default is not what the report says, for speed. The compiler may assume that `sqrt` and others do not give a complex number where the program computes
with inexact numbers. If one does, that is an error with a message that says what to do, never a wrong result:

```scheme root.scm
(display (+ 1.0 (sqrt -4)))
(newline)
```

```sh
$ tower run --r7rs root.scm
1.0+2i
```

Without `--r7rs`, the same program stops with "a complex number where the compiler expected a flonum". A program that imports `(scheme complex)` does not need the option. All
that differs from the report is in [R7RS](R7RS.md#deviations). The option does not take the extensions away.

## What works in which language

| | R7RS | core |
|---|---|---|
| `tower run`, executables, `debug`, `profile`, `record`, `cfg`; the REPL with all its commands | yes | yes |
| projects, `tower new`, `add`, `publish` | yes | no |
| modules that are compiled separately, and side by side | no: a program's libraries are compiled with it | yes: `(use "file.scm")` |
| `specialize`: interpreters that disappear | **not yet** | yes |
| `regexp`: regular expressions | **not yet** | yes |
| low-level procedures, on words and memory | no | yes |

## Which document is about which?

Each one for users says so in its first lines. The others describe the system, whose compiler and run-time library are the same for both languages.
