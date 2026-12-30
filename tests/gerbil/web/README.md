# The link step of a Gerbil web app

`link.ss` is a library in Gerbil. It takes the Scheme that gxc made for the target js and gives what `tower` needs. It reads no folders and runs
no programs. It does what `../modules.py` does and writes the same bytes (`test.sh`).

    (link-program modules: m roots: ids)

- `modules`: a table, or a procedure, from a module's path ("app/main", "app/main~0", "std/js") to its Scheme text, (text . file), or #f. Only
  phase 0: no code for macros. The loader file "a/b" says which parts `(load-module "a/b~0")` there are. Only what is reached is asked for.
- `roots`: the modules that the app starts with. Also `std-roots:`, `runtime:`, `files?:`, `merge:`, `locate:` (see the source).

It returns one value, an alist, which `link->json` writes as JSON:

- `program`: the Scheme text for `tower --gambit --wasm`. A module given with a file is an `(include ...)`, else its text is there. A module given
  as text alone is included as `modules/id.scm`, which `includes` names; never is its text put into the program as it is.
- `files`: with `files?:`, the list for `tower --files`, else #f.
- `manifest`: module id to the names of the page files that its import needs. `manifest->json` writes the bytes that `modules.py` writes.
- `imports`: the `import-js` of the app, in source order: `module`, `from`, `names` ("*" or a list), `file` (the page file it is in; none: the first), `dynamic` (a
  `(js-import "./x.js")` of a file, which runs later: relative to the module that wrote it).
- `warnings`, `errors`: `module`, `importer`, `message`. With errors there is no program.

The same input gives the same bytes, whatever the order in a table.

## In JavaScript

`npm/` is the package `@mighty-gerbils/tower` (not published): `await link({ modules, entries, library })` gives `{ files, manifest, preload,
imports, warnings, errors }`, each file `{ fileName, source, kind }` with a digest in its name. `modules` is path to Scheme text; `library`, a
directory with `id.scm` or `id.scm.br` or a function, gives the rest: Gerbil's runtime and std. It runs link.ss as WebAssembly (`wasm.sh`) and
Tower's compiler as WebAssembly: no native tools. `GERBIL=directory npm/build.sh` fills `npm/dist`, with the `--cold` list made from that Gerbil's runtime; `npm/test.mjs` is the tutorial's app through it, `npm/test-imports.mjs` page files, `import-js` and a library of `.br` files. A page starts
the program with `tower(wasm, { js, imports })`: `js` is what the `.js` file exports, `imports` is `{ "module id": { from: module } }` for the
`import-js` of `imports`, the module as `import(from)` gives it; for a `dynamic` one a function `() => import(...)`, which is called when the
program gets there.

Not yet: page files whose `import-js` come from a function, the address of the `.wasm` apart from that of the `.js`, the command `gerbil web`.

## `gerbil web` (a prototype)

`web.mjs` is `build` and `serve` in JavaScript alone, for node or bun: gerbil-scheme compiles (through gerbil-loader, with its cache), `link()`
makes the WebAssembly, and nothing native runs. The project has `index.html` with one `<script type="module" src="...">`, which only imports:
`.ss` files are the modules that the app starts with. `gerbil-loader` and `@mighty-gerbils/tower` are dependencies of the project.

```sh
node web.mjs build [project] [-o dist] --runtime DIR --std DIR
node web.mjs serve [project] [--port N] --runtime DIR --std DIR
```

`--runtime` and `--std` are Gerbil's sources, until gerbil-scheme ships their Scheme. `test-web.mjs dist` starts what `build` wrote of the
tutorial's app in Chromium; `test-serve.mjs project runtime std` saves a file while `serve` runs and waits for the page to show it.
