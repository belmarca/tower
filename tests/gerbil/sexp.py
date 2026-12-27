"""Read Scheme as Gambit writes it: lists are Python lists (Pair for improper ones), all else is a token."""
import re

TOKEN = re.compile(r'''\s+|;[^\n]*|\#\|.*?\|\#|"(?:\\.|[^"\\])*"|\#\\(?:[a-zA-Z0-9]+|.)|(?:[^\s()'"`;,|\[\]]|\|(?:\\.|[^|\\])*\|)+|,@|[()'`,\[\]]''', re.S)
SHORT = {"'": "quote", "`": "quasiquote", ",": "unquote", ",@": "unquote-splicing"}


class Vector(list):
    pass


class Bytes(Vector):
    pass


class Improper(list):                   # the last element is what follows the dot
    pass


def tokens(text):
    at = 0
    while at < len(text):
        m = TOKEN.match(text, at)
        assert m, text[at:at + 60]
        at = m.end()
        t = m.group()
        if not (t[0].isspace() or t[0] == ";" or t.startswith("#|")):
            yield t


def parse(text):
    """All data of the text."""
    stack, out = [], []
    marks = []                          # abbreviations that wait for a datum, by depth

    def add(x):
        while marks and marks[-1][0] == len(stack):
            x = [marks.pop()[1], x]
        (stack[-1] if stack else out).append(x)

    toks = tokens(text)
    for t in toks:
        if t in ("(", "[", "#("):       # "#(" never comes from TOKEN, which gives "#" first
            stack.append([])
        elif t == "#":
            assert next(toks) == "("
            stack.append(Vector())
        elif t == "#u8":
            assert next(toks) == "("
            stack.append(Bytes())
        elif t in (")", "]"):
            x = stack.pop()
            if len(x) > 2 and x[-2] == ".":
                x = Improper(x[:-2] + [x[-1]])
            add(x)
        elif t in SHORT:
            marks.append((len(stack), SHORT[t]))
        else:
            add(t)
    assert not stack and not marks
    return out
