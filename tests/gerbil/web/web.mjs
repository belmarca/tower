// gerbil web, a prototype, in JavaScript alone: no Gerbil, gxc, gsc or C compiler on the machine.
//
//     node web.mjs build [project] [-o dist] --runtime DIR --std DIR
//
// The project is a folder with index.html; its <script type="module" src="X"> is the app. What X imports of .ss files are the modules that the app
// starts with; its other imports stay JavaScript. gerbil-scheme compiles the modules (gerbil-loader's compile, with its cache), link() of
// @mighty-gerbils/tower makes WebAssembly, and dist gets what a page needs. --runtime and --std: the sources of Gerbil's runtime (bootstrap) and std,
// until gerbil-scheme ships their Scheme.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { promisify } from "node:util";
import { createRequire } from "node:module";
import { pathToFileURL } from "node:url";

const usage = () => { console.error("usage: gerbil web build [project] [-o dist] --runtime DIR --std DIR"); process.exit(2); };

// A package of the project, as node finds it from there
async function load(project, name, file) {
    const require = createRequire(path.join(project, "package.json"));
    let dir;
    for (const root of require.resolve.paths(name) || [])
        if (fs.existsSync(path.join(root, name, "package.json"))) { dir = path.join(root, name); break; }
    if (!dir) throw new Error(`gerbil web: ${name} is not installed: npm install -D ${name}`);
    return { dir, module: await import(pathToFileURL(path.join(dir, file)).href) };
}

// The files that a JavaScript file imports, by the text of its import lines
const IMPORTS = /^[ \t]*import\s+(?:[\w*{}\s,$]+?\s+from\s+)?(["'])([^"'\n]+)\1[ \t]*;?[ \t]*\r?$/gm;
const relative = name => name.startsWith("./") || name.startsWith("../");

function appOf(project) {
    const page = fs.readFileSync(path.join(project, "index.html"), "utf8");
    const tag = /<script\b[^>]*\btype=["']module["'][^>]*\bsrc=["']([^"']+)["'][^>]*>\s*<\/script>/.exec(page);
    if (!tag) throw new Error('gerbil web: index.html has no <script type="module" src="...">');
    const script = path.join(project, tag[1]), text = fs.readFileSync(script, "utf8");
    const entries = [], others = [];
    let rest = text;
    for (const m of text.matchAll(IMPORTS)) {
        const name = m[2];
        if (name.endsWith(".ss")) entries.push(path.resolve(path.dirname(script), name));
        else others.push(relative(name) ? path.resolve(path.dirname(script), name) : name);
        rest = rest.replace(m[0], "");
    }
    if (rest.replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\//g, "").trim())
        throw new Error(`gerbil web: ${tag[1]} may only import, and comment: the prototype writes its own script`);
    return { page, tag: tag[0], entries, others };
}

async function build(project, dist, options) {
    const times = {};
    let last = performance.now();
    const took = name => { const now = performance.now(); times[name] = (times[name] || 0) + now - last; last = now; };
    const loader = await load(project, "gerbil-loader", "dist/compile.js"), tower = await load(project, "@mighty-gerbils/tower", "index.js");
    const compile = file => loader.module.compile(file, { target: "wasm" });
    took("start");

    // The app's modules, and those that they import
    const app = appOf(project), modules = {}, names = new Map(), queue = [...app.entries], seen = new Set();
    while (queue.length) {
        const file = queue.shift();
        if (seen.has(file)) continue;
        seen.add(file);
        const compiled = await compile(file);
        Object.assign(modules, compiled.scheme);
        names.set(compiled.id, file);
        for (const other of compiled.dependencies) if (other.endsWith(".ss") && fs.existsSync(other)) queue.push(other);
    }
    const entries = app.entries.map(file => Array.from(names).find(([, f]) => f === file)[0]);
    took("compile the modules");

    // Gerbil's own Scheme: its runtime as it lies there, and a module of std compiled when it is first asked for
    const std = new Map();
    const library = async id => {
        if (id.startsWith("gerbil/runtime/")) {
            const file = path.join(options.runtime, id.slice("gerbil/runtime/".length) + ".scm");
            return fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null;
        }
        if (!id.startsWith("std/")) return null;
        if (!std.has(id)) {
            const file = path.join(options.std, id.slice("std/".length).split("~")[0] + ".ss");
            if (!fs.existsSync(file)) return null;
            for (const [name, text] of Object.entries((await compile(file)).scheme)) std.set(name, text);
        }
        return std.get(id) ?? null;
    };
    const result = await tower.module.link({ modules, entries, library });
    for (const w of result.warnings) console.error(`gerbil web: ${names.get(w.module) ?? w.module}: warning: ${w.message}`);
    if (result.errors.length)
        throw new Error(result.errors.map(e => `gerbil web: ${names.get(e.module) ?? e.module}: ${e.message}`).join("\n"));
    last = performance.now();
    Object.assign(times, { "compile std": result.timings.collect, "link": result.timings.link, "compile to WebAssembly": result.timings.compile });

    // dist
    fs.rmSync(dist, { recursive: true, force: true });
    fs.mkdirSync(dist, { recursive: true });
    const write = (name, bytes) => { fs.mkdirSync(path.dirname(path.join(dist, name)), { recursive: true }); fs.writeFileSync(path.join(dist, name), bytes); };
    if (fs.existsSync(path.join(project, "public"))) fs.cpSync(path.join(project, "public"), dist, { recursive: true });
    for (const f of result.files) write(f.fileName, f.source);
    write("tower.js", fs.readFileSync(path.join(tower.dir, "dist/tower.js")));

    // A JavaScript file of the project, with what it imports, at the same place in dist; the address of it there
    const copied = new Set();
    const copy = file => {
        const name = path.relative(project, file).split(path.sep).join("/");
        if (name.startsWith("..")) throw new Error(`gerbil web: ${file} is not in the project`);
        if (!copied.has(file)) {
            copied.add(file);
            const bytes = fs.readFileSync(file);
            write(name, bytes);
            if (/\.m?js$/.test(file)) for (const m of bytes.toString().matchAll(IMPORTS)) if (relative(m[2])) copy(path.resolve(path.dirname(file), m[2]));
        }
        return "./" + name;
    };
    const bare = new Set();
    const address = name => path.isAbsolute(name) ? copy(name) : (bare.add(name), name);
    const imports = app.others.map(name => `import ${JSON.stringify(address(name))};\n`);
    // import-js and js-import of the modules: from the folder of the module that asks
    const given = [];
    result.imports.forEach((i, n) => {
        const from = relative(i.from) ? path.resolve(path.dirname(names.get(i.module)), i.from) : i.from;
        const key = `(imports[${JSON.stringify(i.module)}] ||= {})[${JSON.stringify(i.from)}]`;
        if (i.dynamic) given.push(`${key} ||= () => import(${JSON.stringify(address(from))});\n`);
        else { imports.push(`import * as m${n} from ${JSON.stringify(address(from))};\n`); given.push(`${key} = m${n};\n`); }
    });
    const script = result.files.find(f => f.kind === "js").fileName;
    write("main.js", `// Written by gerbil web: the JavaScript of the app, then the program
${imports.join("")}import * as js from ${JSON.stringify("./" + script)};
const imports = {};
${given.join("")}await tower(new URL(${JSON.stringify("./" + result.preload[0])}, import.meta.url).href, { js, imports });
`);
    write("index.html", app.page.replace(app.tag, () => `<script src="./tower.js"></script><script type="module" src="./main.js"></script>`));
    took("write dist");

    // What a server would send: brotli, all files at once
    const compressed = promisify(zlib.brotliCompress);
    const later = name => name.endsWith(".cold.wasm") || name.endsWith(".debug") || /\.wasm$/.test(name) && name !== result.preload[0];
    const listed = fs.readdirSync(dist, { recursive: true }).filter(n => fs.statSync(path.join(dist, n)).isFile()).sort();
    const sizes = await Promise.all(listed.map(async name => {
        const bytes = fs.readFileSync(path.join(dist, name));
        return { name, raw: bytes.length, br: (await compressed(bytes)).length };
    }));
    took("compress, for the sizes");
    const n = x => x.toLocaleString("en-US");
    let first = 0;
    for (const { name, raw, br } of sizes) {
        const when = later(name) ? "later" : "first";
        if (when === "first") first += br;
        console.log(`${(dist + "/" + name).padEnd(40)} ${n(raw).padStart(11)} ${n(br).padStart(9)} br   ${when}`);
    }
    for (const name of bare) console.log(`not found here, for an import map or a bundler: ${name}`);
    const total = Object.values(times).reduce((a, b) => a + b, 0);
    console.log(`first load ${n(Math.round(first / 1000))} KB br, built in ${(total / 1000).toFixed(1)} s`);
    console.log("  " + Object.entries(times).map(([k, v]) => `${k} ${(v / 1000).toFixed(2)}`).join(", "));
}

const args = process.argv.slice(2), options = {};
let command, project = ".", dist;
for (let i = 0; i < args.length; i++) {
    if (args[i] === "-o") dist = args[++i];
    else if (args[i] === "--runtime" || args[i] === "--std") options[args[i].slice(2)] = path.resolve(args[++i]);
    else if (!command) command = args[i];
    else project = args[i];
}
if (command !== "build" || !options.runtime || !options.std) usage();
project = path.resolve(project);
process.chdir(project);                 // the compiler keeps its cache in the node_modules of the folder that we are in
try { await build(project, path.resolve(dist ?? "dist"), options); }
catch (e) { console.error(e.message); process.exit(1); }
process.exit(0);
