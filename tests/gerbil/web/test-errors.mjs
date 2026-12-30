// test-errors.mjs project build-args...: `web.mjs build' of the project with errors put into src/todo.ss and src/element.ss, one after the other:
// where each says it is, and what it shows. A case is [name, file, what is added to it, or a whole new text, the line and column expected from the
// start of what is added, and another place that will do]. It says what differs; status 1 if a place is not the expected one. The project is left as it was.
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";

const [project, ...more] = process.argv.slice(2);
const web = path.join(import.meta.dirname, "web.mjs");
const file = name => path.join(project, "src", name);
const cases = [
    // name, the file that has the error, the text added, the line in it (from 1), the column (from 1, in characters)
    ["an unbound name", "todo.ss", "(def (f) (nope))\n", 1, 11],
    // the innermost unclosed one; Tower's reader, in gxc as WebAssembly, says where the file ends
    ["an unclosed form", "todo.ss", "(def (g)\n  (list 1\n", 2, 3, 3, 1],
    ["one parenthesis too many", "todo.ss", "(def x 1))\n", 1, 10],
    ["a bad form", "todo.ss", "(def y 1)\n  (def)\n", 2, 3],
    ["in an imported file", "element.ss", "(def)\n", 1, 1],
    ["tabs before the column", "todo.ss", "\t\t(def (t) (nope))\n", 1, 13],
    ["beyond the BMP before the column", "todo.ss", '(def (u) (list "\u{1F600}\u{1F600}" nope))\n', 1, 21],
    ["CRLF lines", "todo.ss", "(def (c)\r\n  (nope))\r\n", 2, 4],
];
const originals = new Map(["todo.ss", "element.ss"].map(n => [n, fs.readFileSync(file(n), "utf8")]));
let failed = 0;
try {
    for (const [name, at, added, line, column, line2, column2] of cases) {
        for (const [n, text] of originals) fs.writeFileSync(file(n), text);
        const before = originals.get(at);
        fs.writeFileSync(file(at), before + added);
        const built = spawnSync(process.execPath, [web, "build", project, "-o", "dist-errors", ...more], { encoding: "utf8" });
        const said = built.stderr, place = (l, c) => `src${path.sep}${at}:${before.split("\n").length - 1 + l}:${c}: error`, want = place(line, column);
        const first = said.split("\n")[0], right = built.status !== 0 && (first === want || line2 !== undefined && first === place(line2, column2));
        if (!right) failed++;
        console.log(`${right ? "ok" : "DIFFERS"}: ${name}${right ? "" : `: expected ${want}`}`);
        console.log(said.split("\n").slice(0, 6).map(l => "    " + l).join("\n"));
    }
} finally {
    for (const [n, text] of originals) fs.writeFileSync(file(n), text);
}
process.exit(failed ? 1 : 0);
