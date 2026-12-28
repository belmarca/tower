// Run a program that Tower has compiled to WebAssembly, in any JavaScript engine with tail calls in WebAssembly:
//
//     node runtime/wasm/tower.js program.wasm argument ...        also: deno run -A, gjs, jsc (jsc tower.js -- program.wasm argument ...)
//
// The program asks for some functions of WASI, preview 1. They are here, so nothing but the engine is needed. For each engine there is a host:
//
//     args  environment()  sleep(milliseconds)  exit(status)  load(path)  directory: the current one, or "" if we cannot know
//     read(fd, bytes)  write(fd, bytes)       of the standard files: how many
//     terminal(fd)
//     files: what node:fs has, as far as we use it; or simpleFiles, made of a few operations with whole files
(function () {
    "use strict";
    const G = globalThis;
    const fromUtf8 = bytes => decodeURIComponent(escape(Array.from(bytes, b => String.fromCharCode(b)).join("")));
    const utf8 = s => Uint8Array.from(unescape(encodeURIComponent(s)), c => c.charCodeAt(0));
    const text = bytes => { let s = ""; for (const c of bytes) s += String.fromCharCode(c); try { return decodeURIComponent(escape(s)); } catch (e) { return s; } };
    const failure = code => Object.assign(new Error(code), { code });

    // ---- Hosts
    function nodeHost(process) {                    // Deno has the modules of node, too
        const fs = process.getBuiltinModule("node:fs"), C = fs.constants;
        let input = null;
        // Input from a pipe or a terminal must not make all threads wait: so we open it a second time, for us alone.
        const openInput = () => {
            try {
                const s = fs.fstatSync(0);
                if (s.isFIFO() || s.isCharacterDevice()) return fs.openSync("/dev/stdin", C.O_RDONLY | C.O_NONBLOCK);
            } catch (e) { /* then the usual way */ }
            return 0;
        };
        const pause = new Int32Array(new SharedArrayBuffer(4));
        return {
            args: process.argv.slice(2), directory: process.cwd(), files: fs,
            environment: () => process.env,
            sleep: ms => { Atomics.wait(pause, 0, 0, ms); },
            exit: status => process.exit(status),
            load: path => fs.readFileSync(path),
            read: (fd, bytes) => { if (input === null) input = openInput(); return fs.readSync(input, bytes, 0, bytes.length, null); },
            write: (fd, bytes) => fs.writeSync(fd, bytes, 0, bytes.length),
            terminal: fd => process.getBuiltinModule("node:tty").isatty(fd),
        };
    }

    // For engines that only print lines
    function linePrinter(out, err) {
        const lines = { 1: [], 2: [] }, print = { 1: out, 2: err };
        return {
            write(fd, bytes) {
                let start = 0;
                for (let i = 0; i < bytes.length; i++)
                    if (bytes[i] === 10) { print[fd](text(lines[fd].concat(Array.from(bytes.subarray(start, i))))); lines[fd] = []; start = i + 1; }
                for (let i = start; i < bytes.length; i++) lines[fd].push(bytes[i]);
                return bytes.length;
            },
            flush() { for (const fd of [1, 2]) if (lines[fd].length) print[fd](text(lines[fd])); },
        };
    }

    function gjsHost() {
        const { GLib, Gio } = imports.gi, lines = linePrinter(print, printerr);
        const codes = { NOT_FOUND: "ENOENT", EXISTS: "EEXIST", IS_DIRECTORY: "EISDIR", NOT_DIRECTORY: "ENOTDIR", NOT_EMPTY: "ENOTEMPTY",
                        PERMISSION_DENIED: "EACCES", NO_SPACE: "ENOSPC", READ_ONLY: "EROFS", FILENAME_TOO_LONG: "ENAMETOOLONG", INVALID_FILENAME: "EINVAL" };
        const attempt = f => path => {
            try { return f(path, Gio.File.new_for_path(path)); } catch (e) {
                for (const k in codes) if (e.matches && e.matches(Gio.IOErrorEnum, Gio.IOErrorEnum[k])) throw failure(codes[k]);
                throw e.code && typeof e.code === "string" ? e : failure("EIO");
            }
        };
        let Unix = Gio;
        try { Unix = imports.gi.GioUnix; } catch (e) { /* an older version */ }
        let input = null;
        const none = Gio.FileCreateFlags.NONE;
        const status = attempt((path, file) => {
            const i = file.query_info("standard::type,standard::size,time::modified,time::modified-usec", Gio.FileQueryInfoFlags.NONE, null), type = i.get_file_type();
            return { type: type === Gio.FileType.REGULAR ? 4 : type === Gio.FileType.DIRECTORY ? 3 : 2, size: i.get_size(),
                     time: i.get_attribute_uint64("time::modified") * 1e6 + i.get_attribute_uint32("time::modified-usec") };
        });
        const type = path => { try { return status(path).type; } catch (e) { return 0; } };
        return {
            args: ARGV, directory: GLib.get_current_dir(),
            environment: () => Object.fromEntries(GLib.listenv().map(k => [k, GLib.getenv(k)])),
            sleep: ms => GLib.usleep(Math.ceil(ms * 1000)),
            exit: status => { lines.flush(); imports.system.exit(status); },
            load: path => GLib.file_get_contents(path)[1],
            read(fd, bytes) {
                if (!input) input = new Unix.InputStream({ fd: 0, close_fd: false });
                const b = input.read_bytes(bytes.length, null).toArray();
                bytes.set(b);
                return b.length;
            },
            write: lines.write, terminal: () => false,
            simpleFiles: {
                status,
                read: attempt((path, file) => file.load_contents(null)[1]),
                write: (path, bytes) => attempt((path, file) => {
                    if (bytes.length) file.replace_contents(bytes, null, false, none, null); else file.replace(null, false, none, null).close(null);
                })(path),
                list: attempt((path, file) => {
                    const e = file.enumerate_children("standard::name,standard::type", Gio.FileQueryInfoFlags.NONE, null), names = [];
                    for (let i; (i = e.next_file(null));) names.push(i.get_name());
                    return names;
                }),
                unlink: attempt((path, file) => { if (type(path) === 3) throw failure("EISDIR"); file.delete(null); }),
                rmdir: attempt((path, file) => { if (type(path) !== 3) throw failure(type(path) ? "ENOTDIR" : "ENOENT"); file.delete(null); }),
                mkdir: attempt((path, file) => { file.make_directory(null); }),
                rename: (from, to) => attempt((from, file) => {
                    file.move(Gio.File.new_for_path(to), Gio.FileCopyFlags.OVERWRITE | Gio.FileCopyFlags.NOFOLLOW_SYMLINKS, null, null);
                })(from),
                real: attempt((path, file) => { status(path); return file.get_path(); }),
            },
        };
    }

    function shellHost() {                          // jsc: it can read whole files, and write them, but tells us nothing else
        const lines = linePrinter(G.print, G.printErr || G.print), no = () => { throw failure("ENOSYS"); };
        const contents = path => { try { return new Uint8Array(readFile(path, "binary")); } catch (e) { throw failure("ENOENT"); } };
        return {
            args: Array.from(G.arguments || []), directory: "",
            environment: () => ({}),
            sleep: ms => sleepSeconds(ms / 1000),
            // Its quit takes no status, but an error at the end makes one: 3.
            exit: status => { lines.flush(); if (status) throw new Error("the program ends with status " + status); quit(); },
            load: contents, read: () => 0, write: lines.write, terminal: () => false,
            simpleFiles: {
                read: contents, status: path => ({ type: 4, size: contents(path).length, time: 0 }),
                write: (path, bytes) => { if (!G.writeFile) no(); try { writeFile(path, bytes); } catch (e) { throw failure("EACCES"); } },
                list: no, unlink: no, rmdir: no, mkdir: no, rename: no, real: path => { contents(path); return path; },
            },
        };
    }

    // The part of node:fs that we use, for a host that only knows whole files. They are written when they are closed.
    function wholeFiles(simple) {
        const open = new Map();
        let next = 100;
        return {
            constants: { O_RDONLY: 0, O_WRONLY: 1, O_CREAT: 64, O_TRUNC: 512, O_APPEND: 1024, O_DIRECTORY: 65536 },
            openSync(path, flags) {
                let bytes = new Uint8Array(0), directory = false;
                if (!(flags & 512))
                    try { directory = simple.status(path).type === 3; if (!directory) bytes = simple.read(path); } catch (e) { if (!(flags & 64)) throw e; }
                if (flags & 1) { if (directory) throw failure("EISDIR"); simple.write(path, bytes); }           // so that errors come now
                open.set(++next, { path, bytes, size: bytes.length, at: 0, written: false, directory });
                return next;
            },
            readSync(fd, bytes) {
                const f = open.get(fd);
                if (f.directory) throw failure("EISDIR");
                const part = f.bytes.subarray(f.at, Math.min(f.size, f.at + bytes.length));
                bytes.set(part);
                f.at += part.length;
                return part.length;
            },
            writeSync(fd, bytes) {
                const f = open.get(fd), size = f.size + bytes.length;
                if (size > f.bytes.length) { const more = new Uint8Array(2 * size); more.set(f.bytes.subarray(0, f.size)); f.bytes = more; }
                f.bytes.set(bytes, f.size);
                f.size = size;
                f.written = true;
                return bytes.length;
            },
            closeSync(fd) { const f = open.get(fd); open.delete(fd); if (f.written) simple.write(f.path, f.bytes.slice(0, f.size)); },
            flushAll() { for (const fd of Array.from(open.keys())) try { this.closeSync(fd); } catch (e) { /* the program is over */ } },
            statSync(path) {
                const s = simple.status(path);
                return { size: s.size, mtimeMs: s.time / 1000, isFile: () => s.type === 4, isDirectory: () => s.type === 3, isCharacterDevice: () => false };
            },
            readdirSync: simple.list, unlinkSync: simple.unlink, rmdirSync: simple.rmdir, mkdirSync: simple.mkdir, renameSync: simple.rename, realpathSync: simple.real,
        };
    }

    const isGjs = typeof imports === "object" && !!imports.gi, isNode = typeof process === "object" && !!process.getBuiltinModule;
    const host = isGjs ? gjsHost() : isNode ? nodeHost(process) : shellHost();
    const fs = host.files || wholeFiles(host.simpleFiles), C = fs.constants;
    const exit = status => { if (fs.flushAll) fs.flushAll(); host.exit(status); throw new Error("exit " + status); };

    // ---- WASI
    const errors = { EACCES: 2, EAGAIN: 6, EBADF: 8, EBUSY: 10, EEXIST: 20, EFBIG: 22, EINVAL: 28, EIO: 29, EISDIR: 31, ELOOP: 32, EMFILE: 33, EMLINK: 34, ENAMETOOLONG: 37,
                     ENFILE: 41, ENODEV: 43, ENOENT: 44, ENOMEM: 48, ENOSPC: 51, ENOSYS: 52, ENOTDIR: 54, ENOTEMPTY: 55, ENXIO: 60, EPERM: 63, EPIPE: 64, EROFS: 69,
                     ESPIPE: 70, ETXTBSY: 74, EXDEV: 75, ERR_INVALID_ARG_VALUE: 28 };
    const denoErrors = { NotFound: 44, AlreadyExists: 20, PermissionDenied: 2, NotCapable: 2, NotADirectory: 54, IsADirectory: 31, WouldBlock: 6, BrokenPipe: 64, BadResource: 8 };
    const errorNumber = e => { const n = errors[e.code] || denoErrors[e.name]; if (n) return n; if (e.code || e.errno) return 29; throw e; };
    const guarded = f => (...l) => { try { return f(...l) || 0; } catch (e) { return errorNumber(e); } };

    let memory;
    const view = () => new DataView(memory.buffer), bytesAt = (p, n) => new Uint8Array(memory.buffer, p >>> 0, n >>> 0);          // numbers come as signed
    const put32 = (p, n) => view().setUint32(p >>> 0, n, true), put64 = (p, n) => view().setBigUint64(p >>> 0, BigInt(n), true);

    // Our file descriptors: 3 is the current directory, 4 the root, to which paths are relative. The others have `real', a number of the host; or `bytes'.
    const files = new Map([[0, { standard: true }], [1, { standard: true }], [2, { standard: true }], [3, { path: host.directory, name: "." }], [4, { path: "/", name: "/" }]]);
    const file = fd => { const f = files.get(fd); if (!f) throw failure("EBADF"); return f; };
    const add = f => { let fd = 5; while (files.has(fd)) fd++; files.set(fd, f); return fd; };
    const pathAt = (fd, p, n) => {
        const path = text(bytesAt(p, n)), above = file(fd).path;
        return above === "" || path.startsWith("/") ? path : (above.endsWith("/") ? above : above + "/") + path;
    };
    // As on Linux, but on all systems
    const strings = l => utf8(l.map(s => s + "\0").join(""));
    const special = {
        "/proc/self/environ": () => strings(Object.entries(host.environment()).map(([k, v]) => k + "=" + v)),
        "/proc/self/cmdline": () => strings(host.args),
    };

    const transfer = f => guarded((fd, vectors, count, result) => {
        let total = 0;
        for (let i = 0; i < count; i++) {
            const v = view(), n = v.getUint32(vectors + 8 * i + 4, true);
            const done = f(fd, bytesAt(v.getUint32(vectors + 8 * i, true), n));
            total += done;
            if (done < n) break;
        }
        put32(result, total);
    });
    const encoded = host.args.map(a => utf8(a + "\0"));
    const system = {
        fd_write: transfer((fd, bytes) => { const f = file(fd); return f.standard ? host.write(fd, bytes) : fs.writeSync(f.real, bytes, 0, bytes.length); }),
        fd_read: transfer((fd, bytes) => {
            const f = file(fd);
            if (f.standard)
                try { return host.read(fd, bytes); } catch (e) { if (e.code === "EOF") return 0; throw e; }
            if (f.bytes) { const part = f.bytes.subarray(f.at, f.at + bytes.length); bytes.set(part); f.at += part.length; return part.length; }
            return fs.readSync(f.real, bytes, 0, bytes.length, null);
        }),
        fd_close: guarded(fd => { const f = file(fd); files.delete(fd); if (f.real !== undefined) fs.closeSync(f.real); }),
        fd_fdstat_get: guarded((fd, result) => {
            const f = file(fd);
            bytesAt(result, 24).fill(0);
            view().setUint8(result, f.standard ? (host.terminal(fd) ? 2 : 0) : f.path !== undefined ? 3 : 4);
        }),
        fd_prestat_get: guarded((fd, result) => { const f = file(fd); if (!f.name) throw failure("EBADF"); put32(result, 0); put32(result + 4, f.name.length); }),
        fd_prestat_dir_name: guarded((fd, p, n) => { bytesAt(p, n).set(utf8(file(fd).name).subarray(0, n)); }),
        path_open: guarded((directory, look, p, n, how, rights, inherited, flags, result) => {
            const path = pathAt(directory, p, n);
            if (special[path]) { put32(result, add({ bytes: special[path](), at: 0 })); return; }
            if (how & 2) {
                if (!fs.statSync(path).isDirectory()) throw failure("ENOTDIR");
                const names = [".", ".."].concat(fs.readdirSync(path));
                put32(result, add({ path, names }));
                return;
            }
            const mode = (rights & 64n ? C.O_WRONLY : C.O_RDONLY) | (how & 1 ? C.O_CREAT : 0) | (how & 8 ? C.O_TRUNC : 0) | (flags & 1 ? C.O_APPEND : 0);
            put32(result, add({ real: fs.openSync(path, mode, 0o666) }));
        }),
        path_unlink_file: guarded((directory, p, n) => { fs.unlinkSync(pathAt(directory, p, n)); }),
        path_remove_directory: guarded((directory, p, n) => { fs.rmdirSync(pathAt(directory, p, n)); }),
        path_create_directory: guarded((directory, p, n) => { fs.mkdirSync(pathAt(directory, p, n)); }),
        path_symlink: guarded((text, size, directory, p, n) => {
            if (!fs.symlinkSync) throw failure("ENOSYS");
            fs.symlinkSync(fromUtf8(bytesAt(text, size)), pathAt(directory, p, n));
        }),
        path_rename: guarded((directory, p, n, other, to, bytes) => { fs.renameSync(pathAt(directory, p, n), pathAt(other, to, bytes)); }),
        path_filestat_get: guarded((directory, look, p, n, result) => {
            const path = pathAt(directory, p, n), s = special[path] ? null : (look & 1 || !fs.lstatSync ? fs.statSync : fs.lstatSync)(path);
            bytesAt(result, 64).fill(0);
            view().setUint8(result + 16, !s || s.isFile() ? 4 : s.isDirectory() ? 3 : s.isSymbolicLink && s.isSymbolicLink() ? 7 : s.isCharacterDevice() ? 2 : 0);
            if (!s) return;
            put64(result + 32, s.size);
            put64(result + 48, BigInt(Math.max(0, Math.round(s.mtimeMs * 1000))) * 1000n);
        }),
        // More than WASI says: where any file is, without symbolic links. And we are /proc/self/exe.
        path_readlink: guarded((directory, p, n, buffer, size, result) => {
            const path = pathAt(directory, p, n), real = utf8(fs.realpathSync(path === "/proc/self/exe" ? host.args[0] : path));
            if (real.length > size) throw failure("ENAMETOOLONG");
            bytesAt(buffer, size).set(real);
            put32(result, real.length);
        }),
        fd_readdir: guarded((fd, buffer, size, cookie, result) => {
            const names = file(fd).names, out = bytesAt(buffer, size);
            let used = 0;
            if (!names) throw failure("ENOTDIR");
            for (let i = Number(cookie); i < names.length && used < size; i++) {
                const name = utf8(names[i]), entry = new Uint8Array(24 + name.length), v = new DataView(entry.buffer);
                v.setBigUint64(0, BigInt(i + 1), true);
                v.setUint32(16, name.length, true);
                entry.set(name, 24);
                out.set(entry.subarray(0, size - used), used);
                used += Math.min(entry.length, size - used);
            }
            put32(result, used);
        }),
        proc_exit: exit,
        args_sizes_get(count, size) { put32(count, encoded.length); put32(size, encoded.reduce((n, a) => n + a.length, 0)); return 0; },
        args_get(pointers, at) {
            encoded.forEach((a, i) => { put32(pointers + 4 * i, at); bytesAt(at, a.length).set(a); at += a.length; });
            return 0;
        },
        clock_time_get(which, precision, result) {
            put64(result, Math.round((which === 0 || !G.performance ? Date.now() : performance.now()) * 1e6));
            return 0;
        },
        // Wait for a time, or for files. We cannot ask whether a file is ready, so all are, after a moment: whoever finds nothing there waits again.
        poll_oneoff(asked, events, count, result) {
            const v = view(), ready = [], clocks = [];
            let time = Infinity;
            for (let i = 0; i < count; i++) {
                const s = asked + 48 * i;
                if (v.getUint8(s + 8)) ready.push(s);
                else { const ms = Number(v.getBigUint64(s + 24, true)) / 1e6; clocks.push([s, ms]); time = Math.min(time, ms); }
            }
            const ms = ready.length ? Math.min(time, 2) : time;
            if (ms > 0) host.sleep(ms);
            for (const c of clocks) if (c[1] <= ms) ready.push(c[0]);
            ready.forEach((s, i) => {
                const e = events + 32 * i, key = v.getBigUint64(s, true), type = v.getUint8(s + 8);
                bytesAt(e, 32).fill(0);
                v.setBigUint64(e, key, true);
                v.setUint8(e + 10, type);
            });
            put32(result, ready.length);
            return 0;
        },
    };
    const instance = new WebAssembly.Instance(new WebAssembly.Module(host.load(host.args[0])), { wasi_snapshot_preview1: system });
    memory = instance.exports.memory;
    instance.exports._start();
    exit(0);
})();
