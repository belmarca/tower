// page.js loader.js program.wasm argument...     in node, as a page would run it: without sleeping. So while all its threads wait, the program leaves,
// and comes back by _resume. Unlike browser.py this needs no browser. A program.js next to program.wasm is imported and passed, as a page does it.
const fs = require("node:fs"), vm = require("node:vm"), { pathToFileURL } = require("node:url");
const [loader, program, ...args] = process.argv.slice(2);
// The network of the page is our disk. TOWER_FAIL_FETCH: so many fetches of a cold file fail. TOWER_LAZY: coldLazy. TOWER_TRACE: print what coldTrace is told.
let failures = Number(process.env.TOWER_FAIL_FETCH || 0);
const fetch = path => /\.cold\b.*\.wasm$/.test(path) && failures-- > 0 ? Promise.reject(new Error("the connection is lost")) : fs.promises.readFile(path).then(b => ({ ok: true, arrayBuffer: () => b }), () => ({ ok: false, status: 404, statusText: "Not Found" }));
const page = vm.createContext({ document: {}, console, setTimeout, clearTimeout, performance, TextEncoder, TextDecoder, WebAssembly, URL, fetch });
vm.runInContext(fs.readFileSync(loader, "utf8"), page, { importModuleDynamically: vm.constants && vm.constants.USE_MAIN_CONTEXT_DEFAULT_LOADER });
globalThis.towerObjects = () => page.towerObjects();       // bodies imported here see our globals, not those of the page
const bodies = program.replace(/\.wasm$/, "") + ".js";
(fs.existsSync(bodies) ? import(pathToFileURL(bodies).href) : Promise.resolve())
    .then(js => page.tower(new WebAssembly.Module(fs.readFileSync(program)), { args, js, cold: program.replace(/\.wasm$/, "") + ".cold.wasm", debug: program.replace(/\.wasm$/, "") + ".debug", coldLazy: !!process.env.TOWER_LAZY, coldTrace: process.env.TOWER_TRACE && ((what, name) => console.error("cold: " + what + (name ? " " + name : ""))), write: (fd, bytes) => fs.writeSync(fd, bytes) }))
    .then(done => { process.exitCode = done.status; }, e => { console.error(String(e)); process.exitCode = 70; });
