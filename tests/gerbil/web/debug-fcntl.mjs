// trial only: why std/os/fcntl finds no std/os/device~0~types on Windows
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { createGxc } from "./gxc.mjs";

const dir = path.resolve(process.argv[2]);
for (const [label, list] of [["fcntl", ["fcntl"]], ["device-first", ["device", "fcntl"]], ["user", ["user"]]]) {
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
}
