// link({ modules, entries, library }): a Gerbil web app from the Scheme that gxc made for the target js, to WebAssembly. Two programs in WebAssembly do
// it, with the text handed over here: link.wasm (../link.ss) and Tower's compiler (dist/compiler.wasm). No native tools.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { createRequire } from "node:module";
import { pathToFileURL } from "node:url";

const dist = path.join(import.meta.dirname, "dist"), at = (...p) => path.join(dist, ...p);
const require = createRequire(import.meta.url);
const load = (...p) => import(pathToFileURL(at(...p)).href);      // a path of Windows is not an address

const runtime = ["gambit", "util", "table", "control", "system", "c3", "mop", "mop-system-classes", "error", "interface", "hash", "thread",
                 "readtable", "repl", "loader", "init"].map(m => "gerbil/runtime/" + m + "~0");

// A library: a directory with id.scm or id.scm.br, or a function (id) => text | null | Promise
function reader(library) {
    if (typeof library === "function") return async id => (await library(id)) ?? null;
    if (!library) return async () => null;
    return async id => {
        const file = path.join(library, id + ".scm");
        if (fs.existsSync(file)) return fs.readFileSync(file, "utf8");
        if (fs.existsSync(file + ".br")) return zlib.brotliDecompressSync(fs.readFileSync(file + ".br")).toString("utf8");
        return null;
    };
}

// The modules that link-program may ask for, a few more than it does: the parts of each, and what its import() of a .ss file may mean
async function collect(modules, entries, library) {
    const found = new Map(), seen = new Set(), queue = [...runtime, "std/js", ...entries];
    const read = reader(library);
    while (queue.length) {
        const id = queue.pop();
        if (seen.has(id)) continue;
        seen.add(id);
        const text = Object.hasOwn(modules, id) ? String(modules[id]) : await read(id);
        if (text === null) continue;
        found.set(id, text);
        for (const m of text.matchAll(/\(load-module "([^"]*)"\)/g)) queue.push(m[1]);
        for (const m of text.matchAll(/import\((?:\\"|')(\.\.?\/[^"'\\]*)\.ss/g)) {
            const name = path.posix.normalize(path.posix.join(path.posix.dirname(id), m[1]));
            queue.push(name, path.posix.basename(name));
        }
    }
    return found;
}

let linker, compiler;

async function loadLinker() {
    const before = globalThis.tower;
    globalThis.towerEmbed = true;
    try {
        require(at("link", "tower.js"));
        const run = globalThis.tower, module = await WebAssembly.compile(fs.readFileSync(at("link", "link.wasm")));
        return { run, module, js: await load("link", "link.mjs"), cold: fs.readFileSync(at("link", "link.cold.wasm")) };
    } finally { delete globalThis.towerEmbed; if (before === undefined) delete globalThis.tower; else globalThis.tower = before; }
}

async function runLinker(found, entries) {
    const { run, module, js, cold } = await (linker ||= loadLinker());
    const files = new Map([["/work/program.cold.wasm", cold]]), said = [], decoder = new TextDecoder(), errors = [];
    for (const [id, text] of found) files.set("/work/in/" + id + ".scm", text);
    const result = await run(module, {
        args: ["--json", "in", ...entries], directory: "/work", files, js, cold: "/work/program.cold.wasm",
        write: (fd, bytes) => (fd === 1 ? said : errors).push(decoder.decode(bytes, { stream: true })),
    });
    if (result.status !== 0) throw new Error("the link step failed: " + errors.join(""));
    return JSON.parse(said.join(""));
}

async function loadCompiler() {
    const { createCompiler, readLibrary } = await load("compiler.mjs");
    const libraryFiles = await readLibrary(at("lib"));
    for (const name of fs.readdirSync(at("work"))) libraryFiles["./" + name] = fs.readFileSync(at("work", name));
    return createCompiler({ compilerWasm: fs.readFileSync(at("compiler.wasm")), libraryFiles, options: { gambit: true, level: "small", hashedNames: true } });
}

// split: false makes no cold file: one file of what runs at the start and later, which compiles faster: for a page on this machine.
// keep: a directory that gets what the compiler is given, to compile it with native tools as well
export async function link({ modules, entries, library, keep, split = true }) {
    let last = performance.now();
    const timings = {}, took = name => { const now = performance.now(); timings[name] = now - last; last = now; };
    const found = await collect(modules, entries, library);
    took("collect");
    const linked = await runLinker(found, entries);
    took("link");
    const { warnings, errors } = linked, manifest = JSON.parse(linked.manifest);
    const nothing = { files: [], manifest, preload: [], imports: [], warnings, errors };
    if (errors.length) return nothing;
    const inputs = { "cold.txt": fs.readFileSync(at("cold.txt")) };
    for (const { name, module } of linked.includes) inputs[name] = found.get(module);
    if (linked.files) inputs["app.files"] = linked.files;
    if (keep)
        for (const [name, text] of Object.entries({ "app.scm": linked.program, ...inputs })) {
            fs.mkdirSync(path.dirname(path.join(keep, name)), { recursive: true });
            fs.writeFileSync(path.join(keep, name), text);
        }
    const made = await (await (compiler ||= loadCompiler())).compile(linked.program,
        { name: "app", files: inputs, ...(split && { coldList: "cold.txt" }), ...(linked.files && { fileList: "app.files" }) });
    took("compile");
    const said = made.diagnostics.map(d => ({ module: d.file ?? null, importer: null, message: d.message, severity: d.severity }));
    if (!made.ok) return { ...nothing, errors: said.filter(d => d.severity === "error").map(({ severity, ...d }) => d) };
    const program = JSON.parse(new TextDecoder().decode(made.files["app.json"])).program, stem = program.slice(0, -".wasm".length);
    const kind = name => name.endsWith(".js") ? "js" : name.endsWith(".wasm") ? "wasm" : "data";
    const files = Object.keys(made.files).filter(name => name !== "app.json").sort()
        .map(name => ({ fileName: name, source: made.files[name], kind: kind(name) }));
    if (Object.keys(manifest.modules).length)
        files.push({ fileName: stem + ".files.json", source: new TextEncoder().encode(linked.manifest), kind: "data" });
    const has = name => name in made.files;
    return {
        files, manifest, preload: [program, stem + ".cold.wasm"].filter(has),
        imports: linked.imports.map(({ file, ...i }) => ({ ...i, fileName: file === null ? program : stem + "." + file + ".wasm" })),
        warnings: [...warnings, ...said.filter(d => d.severity !== "error").map(({ severity, ...d }) => d)], errors, timings,
    };
}
