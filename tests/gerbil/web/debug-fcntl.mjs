// trial only: why std/os/fcntl finds no std/os/device~0~types on Windows
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { createGxc } from "./gxc.mjs";

const dir = path.resolve(process.argv[2]);
// does this drive give short names?
const probe = fs.mkdtempSync(path.join(os.tmpdir(), "short."));
fs.writeFileSync(path.join(probe, "device~0~types.scm"), "types");
const alias = path.join(probe, "device~1.scm");
console.log("device~1.scm after device~0~types.scm: " + (fs.existsSync(alias) ? "is " + fs.realpathSync.native(alias) : "not there"));
process.env.TOWER_GXC_TRACE = path.join(probe, "trace");
for (const [label, list] of [["device", ["device"]], ["fcntl", ["fcntl"]]]) {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "dbg.")), cache = path.join(root, "c"), gxc = createGxc({ dir, std: path.join(dir, "std"), cache });
    fs.writeFileSync(path.join(root, "user.ss"), "(import :std/os/fcntl)\n(export)\n");
    console.log("== " + label);
    for (const name of list) {
        try { await gxc.compile(name === "user" ? path.join(root, "user.ss") : path.join(dir, "std/os", name + ".ss")); console.log("ok " + name); }
        catch (e) { console.log("FAILED " + name + ": " + e.message.slice(0, 600)); }
        const at = path.join(cache, "out/std/os");
        console.log(fs.existsSync(at) ? fs.readdirSync(at).filter(n => /^(device|fcntl)/.test(n)).join(" ") : "nothing in out/std/os");
    }
    gxc.close();
    console.log(root);
    for (const top of [root, path.join(dir, "std/os")])
        for (const n of fs.readdirSync(top, { recursive: true }))
            if (/types|(^|[\\/])(device|fcntl)/.test(n)) console.log("  has " + path.relative(root, path.join(top, n)) + " " + fs.statSync(path.join(top, n)).size);
    const ssi = path.join(cache, "out/std/os/device.ssi");
    if (fs.existsSync(ssi)) console.log([...new Set(fs.readFileSync(ssi, "utf8").match(/[^\s()"']*~types[^\s()"'#]*/g))].join("\n"));
}
console.log(fs.existsSync(path.join(probe, "trace")) ? fs.readFileSync(path.join(probe, "trace"), "utf8") : "no trace");
