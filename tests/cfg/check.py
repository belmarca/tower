#!/usr/bin/env python3
"""Is this what src/cfg.scm promises? check.py file.dot|file.html ...

DOT: every statement is one that Graphviz knows, all names are quoted and closed, every edge has its two nodes. Each procedure starts with block 0, and all
its blocks can be reached from there. The end of a block tells which edges leave it: two after a test, one to a return point after a call ...
A page: well-formed, asks for nothing from elsewhere, and contains just the text of the file .dot of the same name, if that is there."""

import re, sys
from html.parser import HTMLParser
from pathlib import Path

QUOTED = r'"(?:[^"\\\n]|\\.)*"'
VALUE = rf"(?:{QUOTED}|[A-Za-z_][A-Za-z_0-9]*|\d+)"
ATTRIBUTES = rf"\[({VALUE}={VALUE}(?:, {VALUE}={VALUE})*)\]"
GRAPH, CLUSTER = re.compile(rf"digraph ({QUOTED}) {{"), re.compile(rf"  subgraph ({QUOTED}) {{")
DEFAULT, LABEL = re.compile(rf"  (?:graph|node|edge) {ATTRIBUTES};"), re.compile(rf"    label={QUOTED};")
NODE, EDGE = re.compile(rf"  (?:  )?({QUOTED}) {ATTRIBUTES};"), re.compile(rf"  ({QUOTED}) -> ({QUOTED}) {ATTRIBUTES};")
ONE = re.compile(rf"({VALUE})=({VALUE})")


class Wrong(Exception):
    pass


def attributes(text):
    return {k: v.strip('"') for k, v in ONE.findall(text)}


def check_dot(text):
    """The number of graphs and of blocks"""
    if re.search(r"[\x00-\x09\x0b-\x1f\x7f]", text):
        raise Wrong("a control character")
    graphs = blocks = 0
    nodes = cluster = None
    for number, line in enumerate(text.split("\n")[:-1], 1):
        if m := GRAPH.fullmatch(line):
            if nodes is not None:
                raise Wrong(f"line {number}: the graph before is still open")
            nodes, clusters, edges, cluster = {}, [], [], None
        elif nodes is None:
            raise Wrong(f"line {number}: outside of a graph: {line}")
        elif line == "}":
            blocks += check_graph(nodes, clusters, edges)
            graphs, nodes = graphs + 1, None
        elif line == "  }":
            cluster = None
        elif CLUSTER.fullmatch(line):
            cluster = []
            clusters.append(cluster)
        elif DEFAULT.fullmatch(line) or LABEL.fullmatch(line):
            pass
        elif m := EDGE.fullmatch(line):
            edges.append((m[1], m[2], attributes(m[3])))
        elif m := NODE.fullmatch(line):
            if m[1] in nodes:
                raise Wrong(f"line {number}: twice: {m[1]}")
            nodes[m[1]] = attributes(m[2])
            if cluster is not None:
                cluster.append(m[1])
        else:
            raise Wrong(f"line {number}: {line}")
    if nodes is not None or not text.endswith("}\n"):
        raise Wrong("the last graph is open")
    return graphs, blocks


def check_graph(nodes, clusters, edges):
    leaving = {name: [] for name in nodes}
    for a, b, look in edges:
        for end in (a, b):
            if end not in nodes:
                raise Wrong(f"an edge without its node: {end}")
        leaving[a].append((b, look))
    count = 0
    for cluster in clusters:
        blocks = [n for n in cluster if nodes[n]["class"] != "other"]
        count += len(blocks)
        if nodes[blocks[0]]["class"] != "entry":
            raise Wrong(f"does not start with its entry: {blocks[0]}")
        reached, to_do = {blocks[0]}, [blocks[0]]
        while to_do:
            for b, look in leaving[to_do.pop()]:
                if look["class"] not in ("make", "tail") and b not in reached:
                    if b not in blocks:
                        raise Wrong(f"control goes elsewhere: {b}")
                    reached.add(b)
                    to_do.append(b)
        for name in blocks:
            if name not in reached:
                raise Wrong(f"cannot be reached: {name}")
            check_end(name, nodes, [e for e in leaving[name] if e[1]["class"] != "make"])
    return count


def check_end(name, nodes, out):
    # A long line goes on in others, with a margin.
    last = [l for l in nodes[name]["label"].split("\\l") if l and not l.startswith("    ")][-1]
    labels = [look["label"] for _, look in out]
    if last.startswith("if "):
        ok = len(out) == 2 and labels[0].startswith("true") and labels[1].startswith("false")
    elif last.startswith("frame: return point"):
        ok = labels == ["returns"] and nodes[out[0][0]]["class"] == "return"
    elif last.startswith(("return ", "trap ")) or last == "...":
        ok = not out
    elif last.startswith("tail call "):
        ok = labels == ["tail call"]
    else:
        ok = len(out) == 1 and labels[0] in ("enter", "goto", "next round")
    if labels and labels[0] == "next round" or any(l.endswith(": next round") for l in labels):
        ok = ok and any(look["class"] == "next" and nodes[b]["class"] == "loop" for b, look in out)
    if not ok:
        raise Wrong(f"{name} ends with {last!r}, but has the edges {labels}")


class Page(HTMLParser):
    EMPTY = {"meta", "input"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.open, self.dot, self.ids = [], "", set()

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if {"src", "href"} & attrs.keys() or tag in ("link", "iframe", "img"):
            raise Wrong(f"asks for something else: {tag} {attrs}")
        self.ids.add(attrs.get("id"))
        if tag not in self.EMPTY:
            self.open.append((tag, attrs.get("id")))

    def handle_endtag(self, tag):
        if not self.open or self.open.pop()[0] != tag:
            raise Wrong(f"</{tag}> at line {self.getpos()[0]} closes something else")

    def handle_data(self, data):
        if self.open and self.open[-1] == ("pre", "dot"):
            self.dot += data


def check(path):
    text = Path(path).read_bytes().decode("utf-8")            # or it is an error
    if not path.endswith(".html"):
        return check_dot(text)
    page = Page()
    page.feed(text)
    page.close()
    if page.open or not text.startswith("<!DOCTYPE html>"):
        raise Wrong(f"still open at the end: {page.open}")
    if used := set(re.findall(r'\$\("([\w-]+)"\)', text)) - page.ids:
        raise Wrong(f"the program looks for what is not there: {used}")
    if re.search(r"\b(?:fetch|import|XMLHttpRequest)\s*\(|@import|url\(", text.replace(page.dot, "").split('<pre id="dot"')[0]):
        raise Wrong("asks the network for something")
    other = Path(path).with_suffix(".dot")
    if other.exists() and other.read_text(encoding="utf-8") != page.dot:
        raise Wrong(f"not the text of {other.name}")
    return check_dot(page.dot)


failed = 0
for path in sys.argv[1:]:
    try:
        print("%s: %d graphs, %d blocks: ok" % (Path(path).name, *check(path)))
    except (Wrong, UnicodeDecodeError) as e:
        failed = 1
        print(f"FAILED: {path}: {e}")
sys.exit(failed)
