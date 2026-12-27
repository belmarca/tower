# Projects

    $ tower new hello           # hello/project.scm, src/main.scm, src/hello/greeting.sld, tests/greeting.scm
    $ cd hello
    $ tower run                 # src/main.scm; tower run -- argument ...
    $ tower test                # each program in tests/, several at once; or: tower test tests/greeting.scm
    $ tower build               # build/hello, an executable; options as for `tower prog.scm`

These work in the project's directory and below. A project is what it says in `project.scm`:

    (project hello
      (version "0.1.0")
      (uses (colors (path "../colors"))))

**Libraries.** `(hello greeting)` is in `src/hello/greeting.sld`. A program finds libraries in its own directory, then in `src/` of its
project, then in those of the projects that this one uses, directly or not, and then among those of Tower (SRFIs). A used project supplies only
libraries whose names start with its own: `(colors ...)`. So a source file says just `(import (colors names))`, as in any R7RS
system, and only `project.scm` knows where that is. Two projects of one name are an error. The compiler reads `project.scm` itself
(`src/r7rs-project.scm`), so `tower run`, `debug`, `record` and the REPL find the same libraries as `tower build`.

**A test** is a program. It fails if it ends with an error or with `(exit #f)`; then `tower test` shows what it printed.

**Calls between libraries cost nothing**: a program is compiled together with the libraries that it uses, whoever wrote them, and what it does not
use is left out. Therefore projects are to be shared as source, never compiled.

**An executable** needs only glibc where it runs (README, Requirements). `LDFLAGS=-static tower build` makes one that needs nothing
at all, twice as large (830 KB became 1.7 MB). The linker's warning about `dlopen` is only of interest to programs that compile code while they run.

## To be decided: projects of others

This is a proposal; nothing of it is built.

    (uses (json "github.com/ann/scheme-json" "1.2.0"))

- **Go's model**: a version is a git tag; there is no registry to run, and none that can go away. Each project names the *least* version it needs, and the
  build takes the highest of these ("minimal version selection", Russ Cox, <https://research.swtch.com/vgo-mvs>). So the same files always give the same
  build, without a solver or a file of locked versions. `project.sums` has a hash of each used project: a tag that was moved is an error.
- **Cargo's commands**: `tower add`, `fetch`, `vendor` (copies all into the project, for builds without a network), `publish` (checks, tests, tags).
- **Nothing runs while something is fetched or built**: no build scripts. A C library is named in the source (`host-link`, HOST.md).
- **No environments** as in Python: they exist as installed packages are shared by all programs there. Here each project says what it uses.
- Packages of Snow (<https://small.r7rs.org/wiki/Snow/>), R7RS's common archive, could be used, too.
