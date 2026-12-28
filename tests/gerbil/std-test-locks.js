// For the tests: Gerbil's own runner has files in memory, with locks. Here they are on the disk, and the locks only hold in this process.
const fs = require("node:fs"), held = new Map();
const key = fd => { const s = fs.fstatSync(fd); return s.dev + ":" + s.ino; };
fs.flockSync = (fd, op) => {
    const k = key(fd), l = (held.get(k) || []).filter(h => h.fd !== fd);
    if (!(op & 8)) {
        if (op & 2 ? l.length : l.some(h => h.exclusive)) throw Object.assign(new Error("EAGAIN"), { code: "EAGAIN" });
        l.push({ fd, exclusive: !!(op & 2) });
    }
    held.set(k, l);
};
const close = fs.closeSync;
fs.closeSync = fd => { for (const [k, l] of held) held.set(k, l.filter(h => h.fd !== fd)); return close(fd); };
