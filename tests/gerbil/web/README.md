# The link step of a Gerbil web app

`link.ss` is a library in Gerbil. It takes the Scheme that gxc made for the target js and gives what `tower` needs. It reads no folders and runs
no programs. It does what `../modules.py` does and writes the same bytes (`test.sh`).

    (link-program modules: m roots: ids)

- `modules`: a table, or a procedure, from a module's path ("app/main", "app/main~0", "std/js") to its Scheme text, (text . file), or #f. Only
  phase 0: no code for macros. The loader file "a/b" says which parts `(load-module "a/b~0")` there are. Only what is reached is asked for.
- `roots`: the modules that the app starts with. Also `std-roots:`, `runtime:`, `files?:`, `merge:`, `locate:` (see the source).

It returns one value, an alist, which `link->json` writes as JSON:

- `program`: the Scheme text for `tower --gambit --wasm`. A module given with a file is an `(include ...)`, else its text is there.
- `files`: with `files?:`, the list for `tower --files`, else #f.
- `manifest`: module id to the names of the page files that its import needs. `manifest->json` writes the bytes that `modules.py` writes.
- `imports`: the `import-js` of the app, in source order: `module`, `from`, `names` ("*" or a list), `file` (the page file it is in; none: the first).
- `warnings`, `errors`: `module`, `importer`, `message`. With errors there is no program.

The same input gives the same bytes, whatever the order in a table.

Not yet: `async link({ modules, entries, library })` in JavaScript around this and `tower` (the package `@mighty-gerbils/tower`), the start option
of `tower.js` that gives the bindings of `imports`, and the command `gerbil web`.
