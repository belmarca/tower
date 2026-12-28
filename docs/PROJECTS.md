# Projects

**Language: Tower Scheme**, or R7RS. [Which language?](LANGUAGES.md)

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

## Projects of others

    $ tower add github.com/ann/json          # its newest version; or github.com/ann/json@1.2.0
    $ tower fetch                            # in a fresh copy of a project: get what it uses, and check that it is what it was
    $ tower vendor                           # copy all of it into vendor/: then builds need neither network nor cache
    $ tower publish                          # test, and make the tag that is a version; you push it

`tower add` writes into `project.scm`, and says how to import it:

    (uses (json "github.com/ann/json" "1.2.0"))

**A version is a git tag**, `v1.2.0`. There is no registry: whoever can push to a repository can publish. An address is `host/path` (by https),
`ssh://...` or `file:///...`; the project must be the top directory of the repository.

**Which version?** `project.scm` names the least one that will do. If several projects use `json`, the build takes the highest version that one of them
names, and never a newer one that nobody asked for. This is "minimal version selection", from Go (Russ Cox,
<https://research.swtch.com/vgo-mvs>). So the same files always give the same build, there is no solver, and no file of locked versions. Versions whose first number differs
need not be compatible: if two are asked for, that is an error.

**`project.sums`** has a hash for each version that somebody asks for. Keep it in git with `project.scm`. If a tag was moved, `tower fetch` and all builds stop.

**Where they are**: in `~/.cache/tower/projects/github.com/ann/json@1.2.0/`, for all projects of a user, read-only (`XDG_CACHE_HOME`, or
`TOWER_PROJECTS`, say another place). Positions in backtraces and in C do not contain that directory. If there is a `vendor/`, only that counts.

**Working on two projects at once**: `(uses (json (path "../json")))` in your own project wins over what others say about `json`. `tower publish`
refuses a project with such a path, as others do not have it.

**What may run?** `tower add`, `fetch` and `vendor` run nothing of what they get: no hooks, no build scripts, no submodules; symbolic links become files.
*Building* is another matter: procedural macros (`(tower syntax)`) run in the compiler, and host code (HOST.md) goes to gcc. So
building somebody's project needs as much trust as running it.

**Not Python's way**: virtual environments keep apart what is installed once for all programs. Here nothing is installed: each project says what it uses.

The commands are those of Rust's Cargo. Later perhaps: packages of Snow (<https://small.r7rs.org/wiki/Snow/>), R7RS's common archive; several projects in one repository.
Tests: `make check-projects`, with repositories in a directory instead of a server.
