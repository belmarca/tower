// test-web.mjs dist [chromium]: what `web.mjs build' made of the tutorial's app (with sync.ss of ../webapp among its imports), served as files to a
// chromium without a window, where ../webapp/drive.js uses it as a user does. Status 0 once drive.js says `done'.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import http from "node:http";
import { spawn, spawnSync } from "node:child_process";

const [dist, browser = "chromium"] = process.argv.slice(2);
// drive.js without the lines that start the program there: here main.js of dist does
const drive = fs.readFileSync(path.join(import.meta.dirname, "../webapp/drive.js"), "utf8")
    .replace(/const js = await import\("\/app\.js"\);[\s\S]*?(?=\n\s*const root =)/, "");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".json": "application/json" };
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "web."));
let child, over = false;
// ends a program with all that it started
const stop = child => {
    if (process.platform === "win32") spawnSync("taskkill", ["/T", "/F", "/PID", String(child.pid)], { stdio: "ignore" });
    else try { process.kill(-child.pid, "SIGKILL"); } catch (e) { /* it has ended */ }
};
const end = ok => {
    if (over) return;
    over = true;
    stop(child);
    setTimeout(() => { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 10 }); process.exit(ok ? 0 : 1); }, 200);
};
const server = http.createServer((request, response) => {
    if (request.method === "POST") {
        let body = "";
        request.on("data", d => body += d).on("end", () => {
            response.end();
            console.log(body);
            if (body.trim() === "done" || body.startsWith("FAILED")) end(body.trim() === "done");
        });
        return;
    }
    let name = request.url.split("?")[0];
    if (name === "/") name = "/index.html";
    const file = path.join(dist, name);
    if (name !== "/drive.js" && !fs.existsSync(file)) { response.writeHead(404); return response.end(); }
    response.writeHead(200, { "Content-Type": types[path.extname(name)] || "application/octet-stream" });
    let bytes = name === "/drive.js" ? drive : fs.readFileSync(file);
    // drive.js goes in at the end of the body, where the elements are, and before the module of the app, which runs later; nothing is stored
    if (name === "/index.html") bytes = bytes.toString().replace('<script src="./tower.js">', '<script>localStorage.clear();</script><script src="./tower.js">').replace('</body>', '<script src="./tower.js"></script><script src="/drive.js"></script></body>');
    response.end(bytes);
});
server.listen(0, "127.0.0.1", () => {
    child = spawn(browser, ["--headless=new", "--disable-gpu", "--no-first-run", "--password-store=basic", "--disable-background-networking",
        "--user-data-dir=" + profile, "http://127.0.0.1:" + server.address().port + "/"], { detached: true, stdio: "ignore" });
    setTimeout(() => { console.log("FAILED: the page said no more for 60 s"); end(false); }, 60000);
});
