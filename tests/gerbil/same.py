#!/usr/bin/env python3
"""python3 -I same.py [-common] [-tables] A B: do the files under A and B, which two compilers of Gerbil have written, contain the same data? Only the layout may differ,
and the numbers in generated names (_g12_, _%x12%_, __tmp12): they count what was expanded before. Those must correspond, one to one, within a file.
-common: only the files of B; A may have more.
-tables: also names of methods and of formal arguments are numbered, and lists that are data (quoted, or in .ssi and .ssxi files) may come in another order:
they are the contents of tables."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sexp import tokens                                                                                     # noqa: E402


def files(top):
    return {os.path.relpath(os.path.join(d, f), top) for d, _, fs in os.walk(top) for f in fs}


GENERATED = re.compile(r"_g\d+_|_%.*?\d+%_|__[a-zA-Z$!?*:<>=/.+-]+\d+|%\d+")


MORE = re.compile(GENERATED.pattern + r"|\bself\d+|\$%[^\s|]+?\d+(?=\Z|\||%_)|\$[a-z]+\d+(?=\Z|\.)|::[a-zA-Z$!?*:<>=/.+-]+\d+(?=\Z|\|)")


def in_order(x, data):
    """The tokens x with the lists in each list that is data sorted, by their numbers only where all else is the same."""
    def key(l):
        text = " ".join(l)
        return re.sub(r"\d+", "", text), [int(n) for n in re.findall(r"\d+", text)]

    stack, quoted = [[]], [data]        # of each open list its elements, as lists of tokens; is it data?
    quote = False
    for t in x:
        if t in "([":
            stack.append([])
            quoted.append(quoted[-1] or quote)
        elif t in ")]":
            l, q = stack.pop(), quoted.pop()
            if q:
                places = [i for i, e in enumerate(l) if e[0] == "("]
                for i, e in zip(places, sorted((l[i] for i in places), key=key)):
                    l[i] = e
            stack[-1].append(["("] + [t for e in l for t in e] + [")"])
        else:
            stack[-1].append([t])
        quote = t == "'"
    return [t for e in stack[0] for t in e]


def first_difference(x, y):
    there, back = {}, {}
    for i, (p, q) in enumerate(zip(x, y)):
        if p != q:
            m, n = GENERATED.findall(p), GENERATED.findall(q)
            if len(m) != len(n) or not m or GENERATED.sub("@", p) != GENERATED.sub("@", q):
                return i
            for u, v in zip(m, n):
                if re.sub(r"\d+", "", u) != re.sub(r"\d+", "", v) or there.setdefault(u, v) != v or back.setdefault(v, u) != u:
                    return i
    return None if len(x) == len(y) else min(len(x), len(y))


common, tables = "-common" in sys.argv[1:-2], "-tables" in sys.argv[1:-2]
if tables:
    GENERATED = MORE
a, b = sys.argv[-2:]
theirs, ours = files(a), files(b)
if common:
    theirs &= ours
same = 0
for f in sorted(theirs | ours):
    if f not in ours or f not in theirs:
        print("only in", a if f in theirs else b, f)
        continue
    x, y = (list(tokens(open(os.path.join(d, f)).read())) for d in (a, b))
    i = first_difference(x, y)
    if i is not None and tables:
        x, y = (in_order(l, f.endswith((".ssi", ".ssxi"))) for l in (x, y))
        i = first_difference(x, y)
    if i is None:
        same += 1
    else:
        print("differs %s at token %d of %d and %d:\n    %s\n    %s" % (f, i, len(x), len(y), " ".join(x[max(0, i - 6):i + 8])[:200], " ".join(y[max(0, i - 6):i + 8])[:200]))
print("%d of %d files are the same" % (same, len(theirs | ours)))
sys.exit(same != len(theirs | ours))
