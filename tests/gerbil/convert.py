#!/usr/bin/env python3
"""Turn the Scheme that gxc writes for Gambit into one R7RS program for Tower.

  python3 -I convert.py [-v] [-declare] [-main name] [-names file] gambit.sld file.scm ... > program.scm

The files are taken in the order given, as if each were loaded after the one before it. What the program wants from Gambit comes from the library (gambit); names
that neither it nor the program defines become procedures that say so when they are called (-v lists them on standard error). -declare: keep (declare (not safe)).
-main: call this procedure with the arguments of the command line. -names: the program wants these, too, for code that it loads.
All that has to do with the syntax of Gambit is here: declarations, #!optional, keywords, constants, calls marked ##fast-call."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scheme import OTHERS, STANDARD                                                                                  # noqa: E402
import ffi                                                                                                              # noqa: E402
from sexp import Bytes, Improper, Vector, parse                                                                    # noqa: E402

FORMS = {"quote", "lambda", "define", "let", "let*", "letrec", "letrec*", "if", "begin", "set!", "cond", "case", "and", "or", "else", "=>", "quasiquote", "do",
         "case-lambda", "delay", "macro-number-dispatch", "when", "unless", "parameterize", "define-syntax", "let-values", "define-values"}
SPECIAL = {"#!void": "(|##void|)", "#!eof": "(|##eof|)", "#!key": "|#!key|", "#!rest": "|#!rest|", "#!optional": "|#!optional|", "#!unbound": "|#!unbound|",
           "#!unbound2": "|#!unbound2|", "#!missing-argument": "missing-argument"}
NARY = {"fx+": "0", "fx*": "1", "##fx+": "0", "##fx*": "1", "fxand": "-1", "##fxand": "-1", "fxior": "0", "##fxior": "0", "fxxor": "0", "##fxxor": "0", "fxmax": None}
PLAIN = re.compile(r"[a-zA-Z_%!$&*/:<=>?^~][a-zA-Z0-9_%!$&*/:<=>?^~.@+-]*\Z")
NUMBER = re.compile(r"[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d+)?\Z|[-+]?\d+/\d+\Z|[-+](inf|nan)\.0\Z")
LOCAL = re.compile(r"_%.*%_\Z|_g\d+_\Z|__[a-z!-]+\d{3,}\Z")
CHARS = {"nul": "null", "page": "x0C", "linefeed": "newline", "vtab": "x0B", "esc": "escape"}

declarations = {}                       # what was declared, and how often
keep = False                            # -declare: Tower has its own
unsafe = False                          # does (declare (not safe)) hold here, and do we keep it?
UNCHECKED = {"##structure-ref", "##structure-set!", "##direct-structure-ref", "##direct-structure-set!"}   # not even these check the type then
hoisted, constants = {}, []             # constants that a program must build: text -> variable
defined, used, assigned = set(), set(), set()
library = False                         # is this file not Gerbil itself? Then its C is for ffi.py; Gerbil only asks what tags Gambit has: (gambit) answers
features = set()                        # of cond-expand: a type that several modules want is defined once
exports = set()                         # of (gambit)


def is_symbol(t):
    return isinstance(t, str) and not (t[0] in '"#' and not t.startswith("##")) and not NUMBER.match(t)


def is_keyword(t):
    return is_symbol(t) and len(t) > 1 and t.endswith(":")


def bare(t):                            # the name of a symbol, without bars
    return re.sub(r"\\(.)", r"\1", t.replace("|", "")) if "|" in t else t


def name(t):
    if "|" in t:
        return "|" + t.replace("|", "") + "|"
    return t if PLAIN.match(t) or t in ("+", "-", "...", "1+", "-1+") and t in ("+", "-", "...") else "|" + t + "|"


def atom(t):                            # a token of the source as one of ours
    if t[0] == '"':
        return t
    if t.startswith("#\\"):
        return "#\\" + CHARS.get(t[2:], t[2:])
    return name(t) if is_symbol(t) else t


def hoist(text):
    if text not in hoisted:
        hoisted[text] = "constant-%d" % len(hoisted)
        constants.append("(define %s %s)" % (hoisted[text], text))
    return hoisted[text]


def keyword(t):
    return hoist('(string->keyword "%s")' % bare(t[:-1]).replace('"', '\\"'))


def needs_building(x):
    return any(map(needs_building, x)) if isinstance(x, list) else x in SPECIAL or is_keyword(x)


def datum(x):
    if not isinstance(x, list):
        return atom(x)
    if isinstance(x, Improper):
        return "(" + " ".join(map(datum, x[:-1])) + " . " + datum(x[-1]) + ")"
    return ("#u8(" if isinstance(x, Bytes) else "#(" if isinstance(x, Vector) else "(") + " ".join(map(datum, x)) + ")"


def built(x):                           # an expression for the constant x
    if not needs_building(x):
        return "'" + datum(x)
    if not isinstance(x, list):
        return SPECIAL[x] if x in SPECIAL else keyword(x)
    if isinstance(x, Improper):
        return "(cons* " + " ".join(map(built, x)) + ")"
    return ("(vector " if isinstance(x, Vector) else "(list ") + " ".join(map(built, x)) + ")"


def quoted(x):
    if isinstance(x, list) and needs_building(x):
        return hoist(built(x))
    return built(x) if isinstance(x, list) or is_symbol(x) or x in SPECIAL else atom(x)


def body(forms):
    """The forms of a body without its declarations: this is the one place that knows about them."""
    out = []
    for f in forms:
        if isinstance(f, list) and f and f[0] == "declare":
            for d in f[1:]:
                d = " ".join(datum(x) if isinstance(x, list) else x for x in d[:2 if len(d) < 4 else 1])
                declarations[d] = declarations.get(d, 0) + 1
        else:
            out.append(f)
    return out


def declared(forms):                    # what of it is for Tower: only with -declare
    kept = [d for f in forms if isinstance(f, list) and f and f[0] == "declare" for d in f[1:] if d[-1] in ("safe", "fixnum", "flonum")]
    return "(declare " + " ".join(map(datum, kept)) + ") " if keep and kept else ""


def sequence(forms):
    global unsafe
    outside = unsafe
    d = declared(forms)
    note(d)
    text = d + (" ".join(map(expression, body(forms))) or "(|##void|)")
    unsafe = outside
    return text


def note(d):
    global unsafe
    unsafe = True if "(not safe)" in d else False if "(safe)" in d else unsafe


def parameters(p):
    """Required ones, optional ones with their defaults, the rest one or None."""
    if isinstance(p, str):
        return [], [], p
    required, optional, rest, state = [], [], None, 0
    items, tail = (p[:-1], p[-1]) if isinstance(p, Improper) else (p, None)
    for x in items:
        if x == "#!optional":
            state = 1
        elif x == "#!rest":
            state = 2
        elif state == 0:
            required.append(x)
        elif state == 1:
            optional.append((x[0], x[1]) if isinstance(x, list) else (x, "#f"))
        else:
            rest = x
    return required, optional, tail or rest


def function(x, own=None):
    """A lambda expression. With optional parameters: a procedure with all of them, called `own' if given, and one that fills in what is missing."""
    required, optional, rest = parameters(x[1])

    def formals(names, rest):
        names = " ".join(map(name, names))
        return "(" + names + (" . " + name(rest) if rest else "") + ")" if names or not rest else name(rest)

    if not optional:
        return "(lambda " + formals(required, rest) + " " + sequence(x[2:]) + ")"
    every = [n for n, _ in optional]
    worker = own or "worker"
    whole = "(lambda " + formals(required + every + ([rest] if rest else []), None) + " " + sequence(x[2:]) + ")"
    clauses = []
    for i in range(len(optional) + 1):
        given = " ".join(map(name, required + every[:i]))
        defaults = " ".join(expression(d) for _, d in optional[i:])
        tail = rest if rest and i == len(optional) else None
        clauses.append("(%s (%s %s %s%s))" % (formals(required + every[:i], tail), worker, given, defaults, (" " + name(rest) if tail else " '()") if rest else ""))
    outer = "(case-lambda " + " ".join(clauses) + ")"
    return (whole, outer) if own else "(let ((worker " + whole + ")) " + outer + ")"


def variable(t):
    if LOCAL.match(t):
        return name(t)
    used.add(name(t))
    return name(t)


def bindings(l):
    return "(" + " ".join("(%s %s)" % (name(v[0]), expression(v[1])) for v in l) + ")"


def expression(x):
    if not isinstance(x, list):
        return SPECIAL[x] if x in SPECIAL else keyword(x) if is_keyword(x) else variable(x) if is_symbol(x) else atom(x)
    if not x:
        return "'()"
    if isinstance(x, Vector):
        return "'" + datum(x)
    h = x[0]
    if isinstance(h, list):
        return "(" + " ".join(map(expression, x)) + ")"
    if h == "quote":
        return quoted(x[1])
    if h == "lambda":
        return function(x)
    if h in ("let", "let*", "letrec", "letrec*"):
        if isinstance(x[1], str):
            return "(let %s %s %s)" % (name(x[1]), bindings(x[2]), sequence(x[3:]))
        if not x[1] and len(body(x[2:])) == 1 and not declared(x[2:]) and not (isinstance(x[-1], list) and x[-1] and x[-1][0] in ("define", "begin")):
            return expression(x[-1])
        return "(%s %s %s)" % (h, bindings(x[1]), sequence(x[2:]))
    if h == "begin":
        return "(begin " + sequence(x[1:]) + ")"
    if h == "cond":
        return "(cond " + " ".join("(" + sequence(c) + ")" for c in x[1:]) + ")"
    if h == "case":
        return "(case " + expression(x[1]) + " " + " ".join("(" + (c[0] if c[0] == "else" else datum(c[0])) + " " + sequence(c[1:]) + ")" for c in x[2:]) + ")"
    if h == "set!":
        assigned.add(name(x[1]))
        return "(set! " + variable(x[1]) + " " + expression(x[2]) + ")"
    if h == "define":                   # an inner one
        if isinstance(x[1], list):
            x = ["define", x[1][0], ["lambda", x[1][1:]] + x[2:]]
        return "(define " + name(x[1]) + " " + expression(x[2]) + ")"
    if unsafe and isinstance(h, str) and h in UNCHECKED:
        h = "##unchecked-" + h[h.index("structure"):]
        x = [h] + x[1:]
    if h == "##c-code" and library:
        return "(" + " ".join([ffi.code(x[1][1], len(x) - 2)] + list(map(expression, x[2:]))) + ")"
    if h == "c-lambda":
        own = ffi.fresh("c-lambda")
        return ffi.wrapped(x[1], x[2], x[3], own) or own
    if h == "##fast-call":
        return "(" + " ".join(map(expression, x[1:])) + ")"
    if h in NARY and len(x) != 3:
        if len(x) < 3:
            return expression(x[1]) if len(x) == 2 else NARY[h]
        return "(%s %s %s)" % (variable(h), expression(x[:-1]), expression(x[-1]))
    if h in ("fx-", "##fx-") and len(x) == 2:
        return "(%s 0 %s)" % (variable(h), expression(x[1]))
    return "(" + " ".join(map(expression, x)) + ")"


def top(x, out):
    if not isinstance(x, list) or not x:
        return
    if x[0] == "define" and isinstance(x[1], list):
        x = ["define", x[1][0], ["lambda", x[1][1:]] + x[2:]]
    if x[0] == "begin":
        for f in x[1:]:
            top(f, out)
    elif x[0] == "declare":
        body([x])
        out.append(declared([x]))
        note(out[-1])
    elif x[0] == "c-declare":
        ffi.declare(x[1])
    elif x[0] == "c-define-type":
        ffi.define_type(x)
    elif x[0] == "c-initialize":
        out.append(ffi.initialize(x[1]))
    elif x[0] == "define-cond-expand-feature":
        features.add(x[1])
    elif x[0] == "cond-expand":
        clause = next(c for c in x[1:] if c[0] == "else" or c[0] in features)
        for f in clause[1:]:
            top(f, out)
    elif x[0] in ("define-type-of-thread", "##meta-info"):
        pass                            # the first is in the library, the second for the C compiler
    elif x[0] == "define":
        n = name(x[1])
        again = n in defined or n in exports or n in STANDARD
        defined.add(n)
        if isinstance(x[2], list) and x[2] and x[2][0] == "c-lambda":
            f = ffi.wrapped(x[2][1], x[2][2], x[2][3], n)
            if f:
                out.append("(define %s %s)" % (n, f))
        elif isinstance(x[2], list) and x[2] and x[2][0] == "lambda" and not again and parameters(x[2][1])[1]:
            own = "|" + n.strip("|") + " all|"
            whole, outer = function(x[2], own)
            out.append("(define %s %s)" % (own, whole))
            out.append("(define %s %s)" % (n, outer))
        else:
            out.append("(%s %s %s)" % ("set!" if again else "define", n, expression(x[2])))
    else:
        out.append(expression(x))


PROCEDURE = re.compile(r"\(define (\|[^|]*\||[^\s()|]+) \((?:case-)?lambda ")


def procedures_first(forms):
    """A module may use a procedure before its definition: Gambit compiles it as a whole, (declare (block)), and there they are from the beginning."""
    later = {m[1] for m in map(PROCEDURE.match, forms) if m}
    seen = set()
    for f in forms:
        m = PROCEDURE.match(f)
        if m:
            seen.add(m[1])
        elif any(n in later and n not in seen for n in re.findall(r"\|[^|]*\||[^\s()|']+", f)):
            return sorted(forms, key=lambda f: 0 if PROCEDURE.match(f) else 1)
    return forms


def main():
    args = sys.argv[1:]
    verbose = args[0] == "-v" and bool(args.pop(0))
    global keep, library
    keep = args[0] == "-declare" and bool(args.pop(0))
    start = args[0] == "-main" and (args.pop(0), args.pop(0))[1]
    if args[0] == "-names":
        used.update(name(n) for line in open((args.pop(0), args.pop(0))[1]) if line[0] != ";" for n in line.split() if n not in OTHERS)
    exports.update(name(t[2] if isinstance(t, list) else t) for t in parse(open(args[0]).read())[0][2][1:])       # name or (rename inside name)
    out = []
    for f in args[1:]:
        text = re.sub(r"'#([su](?:8|16|32|64)|f32|f64)\((?<!u8\()", r"(\1vector ", open(f).read())
        if "(not safe)" in text:        # there Gambit takes the procedure that checks nothing
            text = re.sub(r"(?<=[( ])for-each(?=[ )])", "##for-each", text)
        library = not re.search(r"/gerbil/(?:runtime|expander|compiler)/[^/]*\Z", f)
        ffi.module(f)
        out.append(";;; " + f.split("/bootstrap/")[-1].split("/lib/")[-1])
        if keep:                        # a declaration holds to the end of its file
            out.append("(declare (safe))")
            note(out[-1])
        start_of_file = len(out)
        for x in parse(text):
            top(x, out)
        out[start_of_file:] = procedures_first(out[start_of_file:])
    missing = sorted(n for n in used - defined - FORMS - exports - STANDARD - OTHERS)
    if verbose:
        print("undefined:", " ".join(n for n in missing if not re.search("-exception(\\?|-)", n)), file=sys.stderr)
        print("declared:", declarations, file=sys.stderr)
    # What the program defines although Gambit has it: until then, Gambit's is there.
    if start:                           # as gxc -exe does it
        inside = [m[1] for m in (re.search(r"/(gerbil/(?:runtime|expander|compiler)/[^/]*?|std/.*?)(~0)?\.scm\Z", f) for f in args[1:]) if m]
        inside += ["gerbil/runtime"] + [d for d in ("gerbil/expander", "gerbil/compiler") if any(m.startswith(d + "/") for m in inside)]
        out.append("(|##run-main| (lambda () (gerbil-runtime-init! '(" + " ".join('"%s"' % m for m in dict.fromkeys(inside)) + ")) (apply %s (cdr (command-line)))))" % name(start))
    replaced = sorted(n for n in defined & (exports | STANDARD))
    if verbose:
        print("replaced:", " ".join(replaced), file=sys.stderr)
    print("(import (scheme base) (scheme char) (scheme cxr) (scheme file) (scheme process-context) (scheme case-lambda) %s(gambit) (prefix (gambit-syntax) syntax:)" % (("(only (tower declare) declare) " if keep else "") + ("(tower host) " if ffi.out else "")))
    print("        (prefix (only (scheme base) %s) gambit:) (prefix (only (gambit) %s) gambit:))" % (" ".join(n for n in replaced if n not in exports), " ".join(n for n in replaced if n in exports)))
    for n in replaced:
        print("(define %s gambit:%s)" % (n, n))
    print("(define (not-there name) (lambda l (error \"Gambit's procedure is not there:\" name)))")
    for n in missing:
        m = re.match(r"macro-(.*?-exception)(\?|-(.*))\Z", n)
        if m:                           # generated, as there are a hundred of them
            print("(define (%s x) (exception-%s? x '%s))" % (n, "kind", m[1]) if m[2] == "?" else "(define (%s x) (exception-field x '%s))" % (n, m[3]))
            continue
        print("(define %s (not-there '%s))" % (n, n))
    if ffi.out:
        print("\n".join(ffi.out))
    print("\n".join(constants))
    print("\n".join(out))


main()
