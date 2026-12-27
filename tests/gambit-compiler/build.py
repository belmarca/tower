#!/usr/bin/env python3
"""Make one R7RS program of Gambit's compiler, to be compiled by Tower.

    build.py GAMBIT-SOURCES output.scm

Nothing of Gambit is in this repository (its licences are LGPL and Apache; by Marc Feeley and others): the files are read from
your own copy. What changes on the way:
  - names like ##car are written |##car|, which R7RS can read; #\\linefeed and others are written as numbers;
  - forms that are for Gambit's own expander go: ##include, include, ##namespace, namespace, ##declare; include-adt puts a file in, once;
  - of _host.scm we take the part that its author has put there for other systems, and host.scm adds what that lacks today.
"""
import os
import re
import sys

MODULES = "_utils _source _parms _env _ptree1 _ptree2 _gvm _back _front _prims _t-c-1 _t-c-2 _t-c-3".split()
ADTS = "_envadt _gvmadt _ptreeadt _sourceadt".split()
DROP = {"include", "##include", "namespace", "##namespace", "declare", "##declare", "include-adt", "##define-macro"}
TOKEN = re.compile(r'''\s+|;[^\n]*|\#\|.*?\|\#|"(?:\\.|[^"\\])*"|\#\\(?:[a-zA-Z0-9]+|.)|\|[^|]*\||\#!?[^\s()'"`;,]*|,@|[()'`,]|[^\s()'"`;,|]+''', re.S)


def tokens(text):
    at, out = 0, []
    while at < len(text):
        m = TOKEN.match(text, at)
        assert m, text[at:at + 60]
        at = m.end()
        out.append(m.group())
    return out


def forms(toks):
    """The top level: lists of tokens, one for each datum with the space before it. Datum comments have to stay before theirs."""
    form, depth = [], 0
    for t in toks:
        form.append(t)
        blank = t.isspace() or t.startswith(";") or t.startswith("#|")
        if t == "(" or t == "#(":
            depth += 1
        elif t == ")":
            depth -= 1
        if depth == 0 and not blank and t not in ("'", "`", ",", ",@", "#;", "#"):
            yield form
            form = []
    yield form


def solid(form):
    return [t for t in form if not (t.isspace() or t.startswith(";") or t.startswith("#|"))]


CHARS = {"linefeed": "xa", "page": "xc", "vtab": "xb", "nul": "null", "esc": "escape", "rubout": "delete"}


def translate(t):
    if t.startswith("#\\") and t[2:] in CHARS:
        return "#\\" + CHARS[t[2:]]
    if t.startswith("##"):
        return "|" + t + "|"
    if t.startswith("c#"):              # the namespace of the compiler: here, everything is in it
        return t[2:]
    return t


def nested_drop(form):
    """Inside of procedures: (##declare ...) and (##namespace ...) go as well."""
    out, i = [], 0
    while i < len(form):
        if form[i] == "(" and i + 1 < len(form) and form[i + 1] in ("declare", "##declare", "namespace", "##namespace") \
                and (not out or out[-1] not in ("'", "`")):
            depth = 0
            while True:
                depth += (form[i] == "(") - (form[i] == ")")
                i += 1
                if depth == 0:
                    break
        else:
            out.append(form[i])
            i += 1
    return out


def convert(text, skip=()):
    out = []
    for form in forms(tokens(text)):
        s = solid(form)
        if len(s) > 2 and s[0] == "(" and (s[1] in DROP):
            continue
        if len(s) > 3 and s[:2] == ["(", "define"] and (s[3] if s[2] == "(" else s[2]) in skip:
            continue
        out.append("".join(translate(t) for t in nested_drop(form)))
    return "".join(out)


def main():
    root, output = sys.argv[1:]
    here = os.path.dirname(os.path.abspath(__file__))

    def read(name):
        text = open(os.path.join(root, "gsc", name + ".scm"), encoding="utf-8").read()
        if name == "_source":           # its own reader, which Gambit no longer uses, is from before #;
            old = "((char=? next #\\|)"
            assert text.count(old) == 1
            text = text.replace(old, "((char=? next #\\x3b) (**read-next-char-or-eof re) (**read-datum re) (**read-datum-or-none-or-dot re))\n" + old)
        return text

    ours = open(os.path.join(here, "host.scm"), encoding="utf-8").read()
    names = set(re.findall(r"^\(define \(?([^\s()]+)", ours, re.M))
    defined = set(re.findall(r"^\(define \(?([^\s()]+)", ours, re.M))
    defined |= {n.strip("|") for n in defined}
    host = read("_host")
    start = host.index("'(begin ;") + len("'(begin ;")
    end = host.index("\n)\n", start)
    parts = [ours, convert(host[host.index("\n", start):end], defined)]
    twice = [n for name in ADTS + MODULES for n in re.findall(r"^\(define \(?([^\s()]+)", read(name), re.M) if translate(n) in names]
    if twice:
        sys.exit("host.scm and Gambit both define: " + " ".join(twice))
    for name in ADTS + MODULES:
        parts.append(f"\n;;;; {name}\n" + convert(read(name), defined))
    parts.append(open(os.path.join(here, "main.scm"), encoding="utf-8").read())
    with open(output, "w", encoding="utf-8") as f:
        f.write("\n".join(parts))


main()
