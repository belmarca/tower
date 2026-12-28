// The control for Node: files as streams, the same calculator, and a log through a stream.
//
//     node server.mjs directory port log workers
//
// More than one worker: processes that share the port, by node:cluster.
import cluster from "node:cluster";
import {createWriteStream} from "node:fs";
import {open} from "node:fs/promises";
import {createServer} from "node:http";
import {extname, join, normalize} from "node:path";
import {pipeline} from "node:stream/promises";

const [root, port, logPath, workers] = process.argv.slice(2);
const types = {".html": "text/html; charset=utf-8", ".txt": "text/plain; charset=utf-8", ".css": "text/css; charset=utf-8",
               ".js": "text/javascript; charset=utf-8", ".json": "application/json", ".png": "image/png"};

function calculate(s) {
  let i = 0;
  const small = n => { if (n !== (n | 0)) throw new RangeError("too large"); return n; };
  const sum = () => {
    let left = product();
    for (;;) {
      if (s[i] === "+") i++, left = small(left + product());
      else if (s[i] === "-") i++, left = small(left - product());
      else return left;
    }
  };
  const product = () => {
    let left = factor();
    while (s[i] === "*") i++, left = small(left * factor());
    return left;
  };
  const factor = () => {
    if (s[i] === "(") {
      i++;
      const n = sum();
      if (s[i++] !== ")") throw new SyntaxError("no )");
      return n;
    }
    const start = i;
    while (s[i] >= "0" && s[i] <= "9") i++;
    if (i === start) throw new SyntaxError("no number");
    return small(Number(s.slice(start, i)));
  };
  if (s.length > 64) throw new SyntaxError("too long");
  const n = sum();
  if (i !== s.length) throw new SyntaxError("more than an expression");
  return n;
}

function finish(res, status, text) {
  res.writeHead(status, {"Content-Type": "text/plain; charset=utf-8", "Content-Length": Buffer.byteLength(text)});
  res.end(text);
}

async function sendFile(req, res, path) {
  let file;
  try {
    file = await open(join(root, normalize(path)));
    const info = await file.stat();
    if (!info.isFile()) return finish(res, 404, "Not Found\n");
    res.writeHead(200, {"Content-Type": types[extname(path)] ?? "application/octet-stream", "Content-Length": info.size,
                        "Last-Modified": info.mtime.toUTCString()});
    if (req.method === "HEAD") return res.end();
    await pipeline(file.createReadStream({autoClose: false}), res);
  } catch (error) {
    if (res.headersSent) res.destroy();
    else finish(res, 404, "Not Found\n");
  } finally {
    await file?.close();
  }
}

if (Number(workers) > 1 && cluster.isPrimary) {
  cluster.schedulingPolicy = cluster.SCHED_NONE;
  for (let i = 0; i < Number(workers); i++) cluster.fork();
  process.on("SIGTERM", () => { for (const w of Object.values(cluster.workers)) w.process.kill(); process.exit(0); });
} else {
  const log = createWriteStream(logPath + (cluster.worker ? "." + cluster.worker.id : ""));
  createServer({keepAliveTimeout: 60000, headersTimeout: 10000}, (req, res) => {
    log.write(`${new Date().toISOString()} ${req.method} ${req.url}\n`);
    let path;
    try { path = decodeURIComponent(req.url.split("?")[0]); } catch { return finish(res, 400, "Bad Request\n"); }
    if (path.startsWith("/calc/")) {
      try { finish(res, 200, String(calculate(path.slice(6)))); } catch { finish(res, 400, "Bad Request\n"); }
    } else sendFile(req, res, path);
  }).listen({port: Number(port), host: "127.0.0.1", backlog: 1024});
}
