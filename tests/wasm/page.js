// page.js loader.js program.wasm argument...     in node, as a page would run it: without sleeping. So while all its threads wait, the program leaves,
// and comes back by _resume. Unlike browser.py this needs no browser.
const fs = require("node:fs"), vm = require("node:vm");
const [loader, program, ...args] = process.argv.slice(2);
const page = vm.createContext({ document: {}, console, setTimeout, clearTimeout, performance, TextEncoder, WebAssembly });
vm.runInContext(fs.readFileSync(loader, "utf8"), page);
page.tower(new WebAssembly.Module(fs.readFileSync(program)), { args, write: (fd, bytes) => fs.writeSync(fd, bytes) })
    .then(done => { process.exitCode = done.status; }, e => { console.error(String(e)); process.exitCode = 70; });
