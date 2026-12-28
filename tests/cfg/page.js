// The part of src/cfg.html that needs no browser: reading DOT, and placing the blocks. node page.js page.html ...
"use strict";
const fs = require("fs");
let failed = 0;
for (const path of process.argv.slice(2)) {
  const page = fs.readFileSync(path, "utf8"), from = page.indexOf("// ---- Reading DOT"), to = page.indexOf("// ---- Drawing");
  const dot = page.slice(page.indexOf('<pre id="dot" hidden>') + 21, page.indexOf("</pre>")).replace(/&lt;/g, "<").replace(/&amp;/g, "&");
  new Function(page.slice(page.indexOf("<script>") + 8, page.lastIndexOf("</script>")));       // is all of it JavaScript?
  const { readDot, layout } = new Function("svg", "view", page.slice(from, to) + "; return { readDot, layout };")(() => ({ remove() {} }), { append() {} });
  const wrong = what => { failed = 1; console.log(`FAILED: ${path}: ${what}`); }, start = Date.now();
  let blocks = 0;
  const graphs = readDot(dot);
  if (graphs.length !== (dot.match(/^digraph /gm) || []).length) wrong("not all graphs were read");
  // And one of 800 blocks: tests that jump back and forth
  const large = { name: "large", nodes: new Map(), edges: [], clusters: [], label: "" };
  for (let i = 0; i < 800; i++) large.nodes.set(i, { name: i, label: "block " + i + "\\l" });
  for (let i = 0; i + 1 < 800; i++) for (const to of [i + 1, (i * 7919 + 13) % (i % 5 ? Math.min(800, i + 30) : i + 1)]) large.edges.push({ source: large.nodes.get(i), target: large.nodes.get(to) });
  for (const g of graphs.concat(large)) {
    layout(g);
    const all = [...g.nodes.values()].sort((a, b) => a.y - b.y); blocks += all.length;
    for (const n of all) if (![n.x, n.y, n.w, n.h].every(Number.isFinite)) wrong(`${g.name}: no place for ${n.name}`);
    for (let i = 0; i < all.length; i++) for (let j = i + 1; j < all.length && all[j].y < all[i].y + all[i].h; j++)
      if (all[i].x < all[j].x + all[j].w && all[j].x < all[i].x + all[i].w) wrong(`${g.name}: ${all[i].name} covers ${all[j].name}`);
    for (const e of g.edges) if (!e.points || !e.points.flat().every(Number.isFinite)) wrong(`${g.name}: an edge has no way`);
  }
  if (Date.now() - start > 30000) wrong("takes too long: " + (Date.now() - start) + " ms");
  console.log(`${path.replace(/.*\//, "")}: ${blocks} blocks have places`);
}
process.exit(failed);
