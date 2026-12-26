#!/usr/bin/env python3
"""Random regular expressions and texts: do we find what Python's re finds?

usage: compare.py [first [count [directory]]]

Each pattern is tried as a constant, for which the compiler makes a procedure, and as a string that is known only
at run time. The same numbers are always the same patterns. Restricted to what both mean the same by:
  - Python has no guarantee of linear time: patterns that take it too long are left out
  - in Python, a loop whose body matches the empty string, as (a|b*)*, may go around once more to do so, and then
    its groups are others; such bodies get no groups, and are compared by where the match is
  - $ is \\Z in Python, and \\d \\w \\s are ASCII
"""
import os, random, re, subprocess, sys, tempfile
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

top = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
first = int(sys.argv[1]) if len(sys.argv) > 1 else 0
count = int(sys.argv[2]) if len(sys.argv) > 2 else 200
letters = "ab"

def atom(r, depth, groups):
    k = r.random()
    if depth > 0 and k < 0.35:
        return ("(" if groups and r.random() < 0.6 else "(?:") + either(r, depth - 1, groups) + ")"
    if k < 0.75: return r.choice("aaabbbcé1 ")
    return r.choice([".", "[ab]", "[^a]", "[b-dé-ü]", r"\d", r"\w", r"\s", r"\W", r"[^\d€]", r"\b", r"\B", "^", "$", r"\.", "[]a-]", r"\x61", "€"])

def nullable(p): return re.compile("(?:" + python(p) + r")\Z").match("") is not None or re.search(r"[\^$]|\\[bB]", p)

def piece(r, depth, groups):
    if r.random() < 0.3:
        a = atom(r, depth, groups)
        if a in ("^", "$", r"\b", r"\B"): return a
        if nullable(a): a = atom(r, depth, False) if r.random() < 0.5 else "a"
        if a in ("^", "$", r"\b", r"\B"): return a
        return a + r.choice(["*", "+", "?", "*?", "+?", "??", "{2}", "{1,3}", "{0,2}?", "{2,}", "{,2}"])
    return atom(r, depth, groups)
def sequence(r, depth, groups): return "".join(piece(r, depth, groups) for _ in range(r.choice([0, 1, 1, 2, 2, 3, 4])))
def either(r, depth, groups): return "|".join(sequence(r, depth, groups) for _ in range(r.choice([1, 1, 1, 2, 3])))

def python(p):                           # $ outside of a set
    return re.sub(r"\\.|\[\^?\]?[^\]]*\]|\$", lambda m: r"\Z" if m.group() == "$" else m.group(), p)

def text(r): return "".join(r.choice("aaaabbbbc1 é€.\n-") for _ in range(r.randrange(0, 14)))

def quoted(s): return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'

def matches(rx, s):                      # the loop of `regexp-matches'
    offset = [0]
    for c in s: offset.append(offset[-1] + len(c.encode()))
    i, found = 0, []
    while i <= len(s):
        m = rx.search(s, i)
        if not m: break
        found.append(" ".join("-" if m.start(g) < 0 else "%d-%d" % (offset[m.start(g)], offset[m.end(g)])
                              for g in range(rx.groups + 1)))
        i = m.end() if m.end() > m.start() else m.end() + 1
    return ", ".join(found)

def unsafe(p):                           # a loop inside of which something can be empty, with groups
    try: import re._parser as parser
    except ImportError: import sre_parse as parser
    def width(x): return x.getwidth()[0]
    def walk(tree):
        for op, arg in tree:
            name = str(op)
            if name in ("MAX_REPEAT", "MIN_REPEAT"):
                if width(arg[2]) == 0 and arg[1] > 1: return True
                if walk(arg[2]): return True
            elif name == "SUBPATTERN":
                if walk(arg[3]): return True
            elif name == "BRANCH":
                if any(walk(b) for b in arg[1]): return True
        return False
    return walk(parser.parse(python(p), re.ASCII))

program, expected = ['(include-library "regexp")',
    '(define (show m) (string-join (map (lambda (g) (if (match-start m g) (string-append (number->string (match-start m g)) "-" (number->string (match-end m g))) "-"))'
    ' (iota (quotient (- (vector-length m) 1) 2))) " "))',
    '(define (try name rx texts) (for-each (lambda (s) (print name ": " (string-join (map show (regexp-matches rx s)) ", "))) texts))'], []
for n in range(first, first + count):
    r = random.Random(n)
    p = either(r, 3, True)
    options, flags = [], re.ASCII
    if r.random() < 0.15: options.append("'any-case"); flags |= re.IGNORECASE
    if r.random() < 0.15: options.append("'lines"); flags |= re.MULTILINE
    # With MULTILINE, Python's $ is ours.
    q = p if "'lines" in options else python(p)
    if unsafe(p): continue
    rx = re.compile(q, flags)
    texts = [text(r) for _ in range(8)]
    if "'any-case" in options: texts = [t.upper().replace("É", "é") if i % 2 else t for i, t in enumerate(texts)]
    options = "".join(" " + o for o in options)
    all_texts = "'(" + " ".join(map(quoted, texts)) + ")"
    program.append("(try \"%d constant\" (regexp %s%s) %s)" % (n, quoted(p), options, all_texts))
    program.append("(try \"%d string\" (regexp (string-append %s \"\")%s) %s)" % (n, quoted(p), options, all_texts))
    for kind in ("constant", "string"):
        for t in texts: expected.append(("%d %s: %s" % (n, kind, matches(rx, t)), p, t))

directory = sys.argv[3] if len(sys.argv) > 3 else tempfile.mkdtemp()
name = os.path.join(directory, "random.scm")
open(name, "w").write("\n".join(program) + "\n")
result = subprocess.run([os.path.join(top, "bin/tower"), "run", name], capture_output=True, text=True,
                        timeout=600, env=dict(os.environ, OPT=os.environ.get("OPT", "-O0")))
lines = result.stdout.split("\n")[:-1]
wrong = 0
for (e, p, t), line in zip(expected, lines):
    if e != line:
        wrong += 1
        if wrong <= 20: print("pattern %s\n  text %r\n  Python %s\n  we     %s" % (p, t, e, line))
if result.returncode or len(lines) != len(expected):
    print("exit status %d after %d of %d lines\n%s" % (result.returncode, len(lines), len(expected), result.stderr[:2000]))
    sys.exit(1)
print("%d patterns with 8 texts each: %d wrong" % (len(expected) // 16, wrong))
sys.exit(1 if wrong else 0)
