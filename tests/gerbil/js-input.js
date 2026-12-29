// js-input.js tower.js program [browser]: program.wasm and program.js in a page of chromium without a window, which gets a click every 20 ms
// by the DevTools protocol. Prints what the program writes; status 0 if it ends.
const http = require("http"), fs = require("fs"), os = require("os"), path = require("path"), { spawn } = require("child_process");
const [loader, program, browser = "chromium"] = process.argv.slice(2);
const page = `<!doctype html><meta charset="utf-8"><body style="height: 100vh; margin: 0"><script src="/tower.js"></script><script type="module">
const report = line => fetch("/report", { method: "POST", body: line });
let last = Promise.resolve();
try {
    const js = await import("/p.js");
    await tower("/p.wasm", { js, write: (fd, bytes) => { const s = new TextDecoder().decode(bytes); last = last.then(() => report(s)); } });
    await last; await report("done");
} catch (e) { await report("FAILED: " + (e && e.stack || e)); }
</script>`;
const files = { "/tower.js": [loader, "text/javascript"], "/p.wasm": [program + ".wasm", "application/wasm"], "/p.js": [program + ".js", "text/javascript"] };
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "input."));
let child = null, clicking = null, over = false;
const end = status => {
    if (over) return;
    over = true;
    clearInterval(clicking);
    try { process.kill(-child.pid, "SIGKILL"); } catch (e) { /* it has ended */ }
    setTimeout(() => { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 10 }); process.exit(status); }, 200);
};
const server = http.createServer((request, response) => {
    if (request.method === "POST") {
        let body = "";
        request.on("data", d => body += d).on("end", () => {
            response.end();
            if (body === "done") end(0);
            else { process.stdout.write(body); if (body.startsWith("FAILED")) end(1); }
        });
        return;
    }
    const file = files[request.url];
    if (request.url !== "/" && !file) { response.writeHead(404); return response.end(); }
    response.writeHead(200, { "Content-Type": file ? file[1] : "text/html" });
    response.end(file ? fs.readFileSync(file[0]) : page);
});
const sleep = ms => new Promise(r => setTimeout(r, ms));
server.listen(0, "127.0.0.1", async () => {
    child = spawn(browser, ["--headless=new", "--disable-gpu", "--no-first-run", "--password-store=basic", "--disable-background-networking",
        "--remote-debugging-port=0", "--user-data-dir=" + profile, "http://127.0.0.1:" + server.address().port + "/"], { detached: true, stdio: "ignore" });
    setTimeout(() => { console.log("FAILED: the page did not end in 60 s"); end(1); }, 60000);
    let target = null;
    while (!target && !over) {
        await sleep(50);
        try {
            const port = fs.readFileSync(path.join(profile, "DevToolsActivePort"), "utf8").split("\n")[0];
            target = (await (await fetch("http://127.0.0.1:" + port + "/json/list")).json()).find(t => t.type === "page");
        } catch (e) { /* not there yet */ }
    }
    if (over) return;
    const socket = new WebSocket(target.webSocketDebuggerUrl);
    let id = 0;
    const mouse = type => socket.send(JSON.stringify({ id: ++id, method: "Input.dispatchMouseEvent", params: { type, x: 50, y: 50, button: "left", clickCount: 1 } }));
    socket.onopen = () => clicking = setInterval(() => { mouse("mousePressed"); mouse("mouseReleased"); }, 20);
});
