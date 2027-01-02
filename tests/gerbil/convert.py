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
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scheme import BASE, OTHERS, STANDARD                                                                                  # noqa: E402
from sexp import Bytes, Improper, Vector, parse                                                                    # noqa: E402

FORMS = {"quote", "lambda", "define", "let", "let*", "letrec", "letrec*", "if", "begin", "set!", "cond", "case", "and", "or", "else", "=>", "quasiquote", "do",
         "case-lambda", "delay", "macro-number-dispatch", "when", "unless", "parameterize", "define-syntax", "let-values", "define-values"}
SPECIAL = {"#!void": "(|##void|)", "#!eof": "(|##eof|)", "#!key": "|#!key|", "#!rest": "|#!rest|", "#!optional": "|#!optional|", "#!unbound": "|#!unbound|",
           "#!unbound2": "|#!unbound2|", "#!missing-argument": "missing-argument"}
NARY = {"fx+": "0", "fx*": "1", "##fx+": "0", "##fx*": "1", "fxand": "-1", "##fxand": "-1", "fxior": "0", "##fxior": "0", "fxxor": "0", "##fxxor": "0", "fxmax": None}
PLAIN = re.compile(r"[a-zA-Z_%!$&*/:<=>?^~][a-zA-Z0-9_%!$&*/:<=>?^~.@+-]*\Z")
REAL = r"(\d+\.?\d*|\.\d+)(e[-+]?\d+)?"
NUMBER = re.compile(r"[+-](?:inf|nan)\.0\Z|[-+]?%s\Z|[-+]?\d+/\d+\Z|([-+]?%s)?[-+](%s)?i\Z" % (REAL, REAL, REAL))
LOCAL = re.compile(r"_%.*%_\Z|_g\d+_\Z|__[a-z!-]+\d{3,}\Z")
CHARS = {"nul": "null", "page": "x0C", "linefeed": "newline", "vtab": "x0B", "esc": "escape"}

declarations = {}                       # what was declared, and how often
keep = False                            # -declare: Tower has its own
module = ""                             # -module: something that is in no other file, for the names that we make
unsafe = False                          # does (declare (not safe)) hold here, and do we keep it?
UNCHECKED = {"##structure-ref", "##structure-set!", "##direct-structure-ref", "##direct-structure-set!"}   # not even these check the type then
hoisted, constants = {}, []             # constants that a program must build: text -> variable
defined, used, assigned = set(), set(), set()
exports = set()                         # of (gambit)


def is_symbol(t):
    return isinstance(t, str) and not (t[0] in '"#' and not t.startswith("##")) and not NUMBER.match(t)


def is_keyword(t):
    return is_symbol(t) and len(t) > 1 and t.endswith(":")


ESCAPES = {"a": "\a", "b": "\b", "t": "\t", "n": "\n", "r": "\r"}


def bare(t):                            # the name of a symbol, without bars
    def one(m):
        e = m[1]
        return chr(int(e[1:-1], 16)) if len(e) > 1 else ESCAPES.get(e, e)
    return re.sub(r"\\(x[0-9a-fA-F]+;|.)", one, re.sub(r"\\.|\|", lambda m: "" if m[0] == "|" else m[0], t, flags=re.S), flags=re.S) if "|" in t else t


def name(t):
    if "|" in t:
        return "|" + re.sub(r"[\\|]|[\x00-\x1f\x7f]", lambda m: "\\" + m[0] if m[0] in "\\|" else "\\x%x;" % ord(m[0]), bare(t)) + "|"
    return t if PLAIN.match(t) or t in ("+", "-", "...", "1+", "-1+") and t in ("+", "-", "...") else "|" + t + "|"


def atom(t):                            # a token of the source as one of ours
    if t[0] == '"':
        return re.sub(r"\\(.)", lambda m: {"f": "\\xc;", "v": "\\xb;", "0": "\\x0;"}.get(m[1], m[0]), t, flags=re.S)
    if t.startswith("#\\"):
        return "#\\" + CHARS.get(t[2:], t[2:])
    return name(t) if is_symbol(t) else t


def hoist(text):
    if text not in hoisted:
        hoisted[text] = "constant-%s%d" % (module, len(hoisted))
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
    if h in ("c-lambda", "##c-code"):
        text = foreign(x)
        if text:
            return text
    if h == "##fast-call":
        return "(" + " ".join(map(expression, x[1:])) + ")"
    if h in NARY and len(x) != 3:
        if len(x) < 3:
            return expression(x[1]) if len(x) == 2 else NARY[h]
        return "(%s %s %s)" % (variable(h), expression(x[:-1]), expression(x[-1]))
    if h in ("fx-", "##fx-") and len(x) == 2:
        return "(%s 0 %s)" % (variable(h), expression(x[1]))
    return "(" + " ".join(map(expression, x)) + ")"


# ---- C code: each piece is a procedure of (tower host), defined where the C before it has been declared. gambit.h has the macros.

NUMBERS = {"int": ("int", "int"), "unsigned-int": ("uint32", "unsigned int"), "long": ("long", "long"), "unsigned-long": ("uint64", "unsigned long"), "size_t": ("size", "size_t"),
           "double": ("double", "double"), "float": ("float", "float"), "bool": ("bool", "int"), "short": ("int16", "short"), "unsigned-short": ("uint16", "unsigned short")}
for bits in ("8", "16", "32", "64"):
    NUMBERS["int" + bits] = ("int" + bits, "int" + bits + "_t")
    NUMBERS["unsigned-int" + bits] = ("uint" + bits, "uint" + bits + "_t")
c_types = {}                            # what c-define-type says: name -> (type in C, function that releases it, name of a type of (tower host))
c_code = []                             # where the definitions go
c_count = 0
features = set()
ABOUT_GAMBIT = re.compile(r"___(TB|FLONUM_SELF_TAGGING_TAGS|tSTRUCTURE|USE_2_TAG_BITS_FOR_FIXNUMS)\b")      # asked for by the object system: the stand-in's ##c-code knows


def c_text(t):                          # the characters of a string of the source
    return re.sub(r"\\(x[0-9a-fA-F]+;|\n[ \t]*|.)", lambda m: chr(int(m[1][1:-1], 16)) if len(m[1]) > 1 and m[1][0] == "x" else "" if m[1][0] == "\n" else ESCAPES.get(m[1], m[1]), t[1:-1], flags=re.S)


def c_literal(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def c_type(t):                          # (type in C, function that releases it, our type) of a pointer
    global c_count
    if isinstance(t, str) and t in c_types:
        return c_types[t]
    if isinstance(t, list) and t[0] in ("pointer", "nonnull-pointer"):
        of = c_type(t[1])[0] if isinstance(t[1], list) or t[1] in c_types else c_text(t[1]) if t[1][0] == '"' else NUMBERS.get(t[1], ("", t[1]))[1]
        c_count += 1
        ours = "|c-type %s%d %s|" % (module, c_count, t[2][0] if len(t) > 2 and isinstance(t[2], list) else "pointer")      # foreign-tags looks at it
        release = c_text(t[3]) if len(t) > 3 else None
        c_code.append('(define-host-type %s (c "%s *")%s)' % (ours, of, ' (release (c "%s"))' % release if release else ""))
        return of + " *", release, ours
    return c_text(t), None, None


def host_procedure(parameters, result, text, names):
    """The name of a procedure for the C code `text'. names: how it calls its arguments, with their number after that."""
    global c_count
    c_count += 1
    own = "|c-code %s%d|" % (module, c_count)
    formals, before, given = [], "", []
    for i, t in enumerate(parameters, 1):
        p = "p%d" % i
        value, wrap = p, "%s"
        if t == "scheme-object":
            ours, theirs = "any", "word"
        elif isinstance(t, str) and t in NUMBERS:
            ours, theirs = NUMBERS[t]
        elif t in ("char-string", "UTF-8-string", "nonnull-char-string", "nonnull-UTF-8-string"):
            ours, theirs, value = "string" if t.startswith("nonnull") else "(maybe string)", "char *", "(char *)" + p
        elif t == "nonnull-UTF-8-string-list":
            ours, theirs, value, wrap = "bytes", "__attribute__((cleanup(gambit_free_strings))) char **", "gambit_strings(%s, %s_length)" % (p, p), "(strings->bytes %s)"
        else:
            theirs = c_type(t)[0]
            ours, value = "(maybe pointer)", "(%s)%s" % (theirs, p)
        formals.append("(%s %s)" % (p, ours))
        before += "%s %s%d = %s; (void)%s%d; " % (theirs, names, i, value, names, i)
        given.append(wrap % ("a%d" % i))
    if result == "scheme-object":
        ours, theirs = "any", "word"
    elif result == "void":
        ours, theirs = "void", None
    elif isinstance(result, str) and result in NUMBERS:
        ours, theirs = NUMBERS[result]
    elif result in ("char-string", "UTF-8-string", "nonnull-char-string", "nonnull-UTF-8-string"):
        ours, theirs = "string" if result.startswith("nonnull") else "(maybe string)", "const char *"
    else:
        theirs, _, ours = c_type(result)
        ours = "(maybe %s)" % ours
    if re.match(r"\s*[A-Za-z_]\w*\s*\Z", text):
        call = "%s(%s)" % (text.strip(), ", ".join("%s%d" % (names, i + 1) for i in range(len(parameters))))
        text = call + ";" if theirs is None else "return %s;" % call
    else:
        if names == "___arg":
            text = text.replace("___ARG", "___arg")
        text = re.sub(r"\b___return\b", "return", text)
        variable = next((v for v in ("___result", "___RESULT") if theirs and re.search(r"\b%s\b" % v, text)), None)
        if variable:
            text = "%s %s%s; {\n%s\n } return %s;" % (theirs, variable, " = VOID" if theirs == "word" else "", text, variable)
        else:
            text = "{\n%s\n }" % text
    c_code.append("(define-host (%s %s) %s (c %s))" % (own, " ".join(formals), ours, c_literal(before + text)))
    if "process_fork_fn" in text:       # what is started gets its value in Scheme: gambit-devices.scm
        given[0] = "%s %s" % (own, given[0])
        return "(lambda (%s) (process-device (%s)))" % (" ".join("a%d" % (i + 1) for i in range(len(given))), " ".join(given))
    if any(g != "a%d" % i for i, g in enumerate(given, 1)):
        return "(lambda (%s) (%s %s))" % (" ".join("a%d" % (i + 1) for i in range(len(given))), own, " ".join(given))
    return own


def foreign(x):                         # the forms for C code: an expression, or None if x is no such form
    if x[0] == "c-lambda":
        return host_procedure(x[1], x[2], c_text(x[3]), "___arg")
    if x[0] == "##c-code":
        text = c_text(x[1][1] if isinstance(x[1], list) else x[1])
        if ABOUT_GAMBIT.search(text):
            return None
        double = "___F64BOX" in text
        return "(" + " ".join([host_procedure(["scheme-object"] * (len(x) - 2), "double" if double else "scheme-object", text.replace("___F64BOX", ""), "___ARG")] + [expression(a) for a in x[2:]]) + ")"
    return None


def foreign_definition(x):              # is x one, for the top level?
    if x[0] == "c-declare":
        text = "(host-declare (c %s))" % c_literal(c_text(x[1]) + "\n")
        if text not in c_code:           # in a whole program two modules may have the same, as std/format/writer and std/encoding/json/writer
            c_code.append(text)
    elif x[0] == "c-define-type":
        c_types[x[1]] = c_type(x[2])
    elif x[0] == "c-initialize":
        c_code.append("(%s)" % host_procedure([], "void", c_text(x[1]) + ";", "___arg"))
    else:
        return False
    return True


def top(x, out):
    if not isinstance(x, list) or not x:
        return
    if x[0] == "include" and x[1].endswith('.scm"') and os.path.exists(c_text(x[1])):       # gxc -full-program-optimization
        for y in parse(source(c_text(x[1]))):
            top(y, out)
        return
    if x == ["gerbil-main"]:             # how such a program starts
        out.append("(|##run-main| gerbil-main)")
        used.add("gerbil-main")
        return
    if x[0] == "##namespace" or foreign_definition(x) or x == ["include", '"~~lib/_gambit#.scm"']:       # those macros of Gambit are procedures of (gambit)
        return
    if x[0] == "define" and isinstance(x[1], list):
        x = ["define", x[1][0], ["lambda", x[1][1:]] + x[2:]]
    if x[0] == "begin":
        for f in x[1:]:
            top(f, out)
    elif x[0] == "cond-expand":          # the library asks only for features that it defines itself
        for clause in x[1:]:
            if clause[0] == "else" or clause[0] in features:
                for f in clause[1:]:
                    top(f, out)
                break
    elif x[0] == "define-cond-expand-feature":
        features.add(x[1])
    elif x[0] == "declare":
        body([x])
        out.append(declared([x]))
        note(out[-1])
    elif x[0] in ("define-type-of-thread", "##meta-info"):
        pass                            # the first is in the library, the second for the C compiler
    elif x[0] == "define":
        n = name(x[1])
        again = n in defined or n in exports or n in STANDARD
        defined.add(n)
        if isinstance(x[2], list) and x[2] and x[2][0] == "lambda" and not again and parameters(x[2][1])[1]:
            own = "|" + n.strip("|") + " all|"
            whole, outer = function(x[2], own)
            out.append("(define %s %s)" % (own, whole))
            out.append("(define %s %s)" % (n, outer))
        else:
            out.append("(%s %s %s)" % ("set!" if again else "define", n, expression(x[2])))
    else:
        out.append(expression(x))


def source(f):                          # vectors of numbers become expressions here
    return re.sub(r"'#([fsu])(8|16|32|64)\(", lambda m: m[0] if m[1] + m[2] == "u8" else "(%s%svector " % (m[1], m[2]), open(f).read())


def main():
    args = sys.argv[1:]
    verbose = args[0] == "-v" and bool(args.pop(0))
    global keep, module, c_code
    replaced_there = None
    if args[0] == "-module":             # code for a running program (tower --extension); the file says which names that defines itself
        replaced_there = set(open((args.pop(0), args.pop(0))[1]).read().split())
        module = "%x:" % zlib.crc32(args[-1].encode())
    keep = args[0] == "-declare" and bool(args.pop(0))
    start = args[0] == "-main" and (args.pop(0), args.pop(0))[1]
    if args[0] == "-names":
        used.update(name(n) for line in open((args.pop(0), args.pop(0))[1]) if line[0] != ";" for n in line.split() if n not in OTHERS)
    exports.update(name(t[2] if isinstance(t, list) else t) for t in parse(open(args[0]).read())[0][2][1:])       # name or (rename inside name)
    out = c_code
    for f in args[1:]:
        out.append(";;; " + f.split("/bootstrap/")[-1].split("/lib/")[-1])
        if keep:                        # a declaration holds to the end of its file
            out.append("(declare (safe))")
            note(out[-1])
        for x in parse(source(f)):
            top(x, out)
    if c_count or any(l.startswith("(host-declare") for l in out):
        out.insert(0, '(host-declare (c "#include \\"%s/gambit.h\\"\\n"))' % os.path.dirname(os.path.abspath(__file__)))
    host = "(only (tower host) host-declare define-host define-host-type) " if c_count else ""
    missing = sorted(n for n in used - defined - FORMS - exports - STANDARD)
    if verbose:
        print("undefined:", " ".join(n for n in missing if not re.search("-exception(\\?|-)", n)), file=sys.stderr)
        print("declared:", declarations, file=sys.stderr)
    # What the program defines although Gambit has it: until then, Gambit's is there.
    if start:                           # as gxc -exe does it
        inside = [m[1] for m in (re.search(r"/(gerbil/(?:runtime|expander|compiler)/[^/]*?)(~0)?\.scm\Z", f) for f in args[1:]) if m]
        inside += ["gerbil/runtime"] + [d for d in ("gerbil/expander", "gerbil/compiler") if any(m.startswith(d + "/") for m in inside)]
        out.append("(|##run-main| (lambda () (gerbil-runtime-init! '(" + " ".join('"%s"' % m for m in dict.fromkeys(inside)) + ")) (apply %s (cdr (command-line)))))" % name(start))
    elif name("##main-set!") in used:
        out.append("(|##start-main|)")
    replaced = sorted(n for n in defined & (exports | STANDARD))
    if verbose:
        print("replaced:", " ".join(replaced), file=sys.stderr)
    if replaced_there is not None:      # the rest are variables of the program, or of other modules
        def but(library, names):
            names = sorted(names & (replaced_there | defined))
            return "(except %s %s)" % (library, " ".join(names)) if names else library
        text = "\n".join(constants + out)
        for n in missing:
            if n.startswith("|##") and name(n.strip("|")[2:]) in (exports | STANDARD | OTHERS) - defined - replaced_there:
                text = text.replace(n, name(n.strip("|")[2:]))      # ##name is Gambit's `name' that checks nothing
        print("(import %s (scheme char) (scheme cxr) (scheme file) (scheme process-context) (scheme case-lambda) %s%s%s (prefix (gambit-syntax) syntax:))"
              % (but("(scheme base)", BASE), host, "(only (tower declare) declare) " if keep else "", but("(gambit)", exports)))
        print(text)
        return
    print("(import (scheme base) (scheme char) (scheme cxr) (scheme file) (scheme process-context) (scheme case-lambda) %s%s(gambit) (prefix (gambit-syntax) syntax:)" % (host, "(only (tower declare) declare) " if keep else ""))
    print("        (prefix (only (scheme base) %s) gambit:) (prefix (only (gambit) %s) gambit:))" % (" ".join(n for n in replaced if n not in exports), " ".join(n for n in replaced if n in exports)))
    for n in replaced:
        print("(define %s gambit:%s)" % (n, n))
    print("(define (not-there name) (lambda l (error \"Gambit's procedure is not there:\" name)))")
    for n in missing:
        m = re.match(r"macro-(.*?-exception)(\?|-(.*))\Z", n)
        if m:                           # generated, as there are a hundred of them
            print("(define (%s x) (exception-%s? x '%s))" % (n, "kind", m[1]) if m[2] == "?" else "(define (%s x) (exception-field x '%s))" % (n, m[3]))
            continue
        plain = name(n.strip("|")[2:]) if n.startswith("|##") else None
        if plain in exports | STANDARD | OTHERS:   # ##name is Gambit's `name' that checks nothing
            print("(define %s %s%s)" % (n, "gambit:" if plain in replaced else "", plain))
            continue
        if n not in OTHERS:              # those are imported
            print("(define %s (not-there '%s))" % (n, n))
    print("\n".join(constants))
    print("\n".join(out))


main()
