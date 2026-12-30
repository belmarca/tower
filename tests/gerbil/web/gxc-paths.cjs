// Windows names for gxc as WebAssembly. Gerbil and Gambit in it know only names that start with "/", and split GERBIL_LOADPATH at ":", so
// D:\a\lib would be three wrong names. In the compiler it is /@D/a/lib; the files of its process are given that name back, D:\a\lib.
// Elsewhere all this changes nothing. lib: path, or path.win32 in a test.
"use strict";
const nodePath = require("node:path");
const INSIDE = /^\/@([A-Za-z])(?=\/|$)/;

// what the compiler is told of the file p
function inside(p, lib = nodePath) {
    if (lib.sep === "/") return p;
    return lib.resolve(p).replace(/^([A-Za-z]):[\\/]*/, "/@$1/").replaceAll("\\", "/").replace(/(?<=^\/@[A-Za-z])\/$/, "");
}
// the file that the compiler's name p means
function outside(p, lib = nodePath) {
    if (lib.sep === "/" || !INSIDE.test(p)) return p;
    return lib.normalize(p.replace(INSIDE, "$1:").replace(/^([A-Za-z]:)$/, "$1/"));
}
// a message of the compiler, with the names as the user knows them
const message = (text, lib = nodePath) => lib.sep === "/" ? text : text.replace(/\/@([A-Za-z])(?=\/)/g, "$1:");

// every function of fs, and of fs.promises, takes the compiler's names. What gives a file's true name gives the compiler's, but only when it
// was asked with one: node asks with the names of Windows, to find its own modules, and must get those.
function mapFs(fs, lib) {
    const gives = /^(realpath|readlink|native)/;
    const wrap = (f, name) => {
        const wrapped = function (...args) {
            let ours = false;
            const result = f.apply(this, args.map(a => typeof a === "string" && INSIDE.test(a) ? (ours = true, outside(a, lib)) : a));
            return ours && gives.test(name) && typeof result === "string" ? inside(result, lib) : result;
        };
        for (const key of Object.keys(f)) wrapped[key] = typeof f[key] === "function" ? wrap(f[key], key) : f[key];
        return wrapped;
    };
    for (const object of [fs, fs.promises])
        for (const key of Object.keys(object || {}))
            if (typeof object[key] === "function" && /^[a-z]/.test(key)) object[key] = wrap(object[key], key);
    return fs;
}

module.exports = { inside, outside, message, mapFs };

// as --require of the compiler's process
if (process.platform === "win32" && process.env.TOWER_GXC_PATHS) {
    mapFs(require("node:fs"), nodePath);
    require("node:module").syncBuiltinESMExports();
}
