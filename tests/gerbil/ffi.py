"""The C of a Gerbil program: c-lambda, c-declare, c-define-type and ##c-code of Gambit as the forms of Tower, see docs/HOST.md.

    (c-declare "text")                      (host-declare (c "text"))
    (c-define-type T* (pointer T (T*) "f")) (define-host-type |T*| (c "T*") (release (c "f")))
    (c-lambda (int T*) int "code")          (define-host (name (___arg1 int) (___arg2 (maybe |T*|))) int (c "code"))
    (##c-code "code" x)                     (define-host (code-1 (___ARG1 any)) any (c "code")), and (code-1 x)

What Gambit's macros mean for our values is in gambit.h. All modules come into one file of C, one after the other, so a type has its name for all of them."""
import os
import re

SAME = {"scheme-object": "any", "int": "int", "unsigned-int": "unsigned", "long": "long", "unsigned-long": "unsigned-long", "size_t": "size", "ssize_t": "ssize", "int8": "int8",
        "unsigned-int8": "uint8", "int16": "int16", "unsigned-int16": "uint16", "int32": "int32", "unsigned-int32": "uint32", "double": "double", "float": "float", "bool": "bool", "void": "void"}
STRINGS = {"char-string", "UTF-8-string", "nonnull-char-string", "nonnull-UTF-8-string"}
WIDE = {"int64": "int64_t", "unsigned-int64": "uint64_t", "unsigned-long": "unsigned long"}      # these may need more than the 61 bits of a fixnum: two halves
LISTS = {"nonnull-UTF-8-string-list", "nonnull-char-string-list"}

out = []                                # what comes before the program
types, count = {}, [0]
functions, renamed = {}, {}             # static functions of C by name, with their module; those of this module that another one has, too

guarded = set()                         # the declarations so far


def module(path):                       # what follows is of this one
    renamed.clear()
    renamed["module"] = path


def string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def text_of(token):                     # of a string in the source
    t = re.sub(r"\\(x[0-9a-fA-F]+;|.)", lambda m: chr(int(m[1][1:-1], 16)) if m[1][0] == "x" and len(m[1]) > 1 else {"n": "\n", "t": "\t", "r": "\r"}.get(m[1], m[1]), token[1:-1], flags=re.S)
    return re.sub(r"[A-Za-z_]\w*", lambda m: renamed.get(m[0], m[0]), t) if len(renamed) > 1 else t


def header():
    out.append("(host-declare (c %s))" % string(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gambit.h")).read()))


def declare(token):
    if not out:
        header()
    text = text_of(token)
    if text in guarded and re.search(r"#ifndef (\w+)\s*\n\s*#define \1\b", text):      # a header file, for the second time
        return
    guarded.add(text)
    if "#ifndef ___GERBIL_FFI" not in text:                  # those with this guard are the same everywhere
        for n in re.findall(r"^static\b[^;{}()=]*?\b(\w+)\s*\([^;{}]*\)\s*\{", text, re.M):
            if functions.setdefault(n, renamed.get("module")) != renamed.get("module"):
                renamed[n] = "%s_%d" % (n, len(functions))
        for n in re.findall(r"^[ \t]*#[ \t]*define[ \t]+([a-z]\w*)", text, re.M):      # a macro is for its module, too: one of std's tests has its own `kill'
            renamed.setdefault(n, "%s_%d" % (n, len(guarded)))
    out.append("(host-declare (c %s))" % string(text_of(token)))


def define_type(x):                     # (c-define-type name "C") or (c-define-type name* (pointer name (tag ...) ["release"]))
    n, t = x[1], x[2]
    if n in types:
        return
    if isinstance(t, str):
        types[n] = text_of(t)
        return
    types[n] = types.get(t[1], t[1]) + "*"
    out.append("(define-host-type |%s| (c %s)%s)" % (n, string(types[n]), " (release (c %s))" % (t[3] if len(t) > 3 else '"___no_release"')))
    out.append("(register-host-type! |%s?| '(%s))" % (n, " ".join("|%s|" % tag for tag in t[2])))


def fresh(kind):
    count[0] += 1
    return "|%s %d|" % (kind, count[0])


def returns(code):                      # ___return is a statement in Gambit's C
    return re.sub(r"___return\s*;", "return;", re.sub(r"___return\s*\(", "return (", code))


def wrapped(parameters, result, code, own):
    """A c-lambda, as the definition of a host procedure called own; or its name and a procedure of Scheme that calls it, if arguments or the result need that."""
    if not out:
        header()
    code, formals, names, given, before, plain = text_of(code), [], [], [], "", True
    code = re.sub(r"\b___ARG(\d+)\b", r"___arg\1", code)     # the object itself, which the C code only wants where the type is scheme-object
    if re.fullmatch(r"\w+", code):
        code = "%s(%s)" % (code, ", ".join("___arg%d" % (i + 1) for i in range(len(parameters))))
        code = code + ";" if result == "void" else "return " + code + ";"
    for i, t in enumerate(parameters):
        a, v = "___arg%d" % (i + 1), "a%d" % (i + 1)
        names.append(v)
        if t in WIDE:
            plain = False
            formals += ["(%s_high int64)" % a, "(%s_low uint32)" % a]
            before += "%s %s = (%s)((uint64_t)%s_high << 32 | %s_low); " % (WIDE[t], a, WIDE[t], a, a)
            given += ["(ffi-high %s)" % v, "(ffi-low %s)" % v]
        elif t in LISTS:
            plain = False
            formals.append("(%s_strings bytes)" % a)
            before += "___STRINGS(%s, %s_strings, %s_strings_length); " % (a, a, a)
            given.append("(ffi-strings %s)" % v)
        else:
            formals.append("(%s %s)" % (a, SAME.get(t) or ("string" if t in STRINGS and "nonnull" in t else "(maybe string)" if t in STRINGS else "(maybe |%s|)" % t)))
            assert t in SAME or t in STRINGS or t in types, t
            given.append(v)
    if "___result" in code:
        code = "%s ___result; %s return ___result;" % (c_type(result), code)
    c_result = result if result == "void" else WIDE.get(result)
    if result in WIDE:
        plain, r = False, "(list (high int64) (low uint32))"
        out.append("(host-declare (c %s))" % string("static %s ___code_%d(%s) { %s%s }" % (c_result, count[0], ", ".join(map(c_parameter, enumerate(parameters))), "", returns(code))))
        code = "%s r = ___code_%d(%s); *high = (int64_t)((int64_t)r >> 32); *low = (uint32_t)r;" % (c_result, count[0], ", ".join("___arg%d" % (i + 1) for i in range(len(parameters))))
        if c_result != "int64_t":
            code = code.replace("(int64_t)((int64_t)r >> 32)", "(int64_t)((uint64_t)r >> 32)")
        count[0] += 1
    else:
        r = SAME.get(result) or ("(maybe string)" if result in STRINGS else "(maybe |%s|)" % result)
        assert result in SAME or result in STRINGS or result in types, result
        code = returns(code)
    process = "gerbil_process_fork_fn" in code               # the result is a process, or the number of an error
    host = own if plain and not process else fresh("host")
    out.append("(define-host (%s%s) %s (c %s))" % (host, "".join(" " + f for f in formals), r, string(before + code if ";" in before + code else code + ";")))
    if plain and not process:
        return None
    call = "(%s%s)" % (host, "".join(" " + g for g in given))
    return "(lambda (%s) %s)" % (" ".join(names), "(ffi-whole %s)" % call if result in WIDE else "(process-device %s)" % call if process else call)


C = {"scheme-object": "word", "unsigned-int": "unsigned", "unsigned-long": "unsigned long", "int8": "int8_t", "unsigned-int8": "uint8_t", "int16": "int16_t", "unsigned-int16": "uint16_t",
     "int32": "int32_t", "unsigned-int32": "uint32_t", "int64": "int64_t", "unsigned-int64": "uint64_t"}


def c_type(t):
    return "const char *" if t in STRINGS else "char **" if t in LISTS else types.get(t) or C.get(t, t)


def c_parameter(p):
    return "%s ___arg%d" % (c_type(p[1]), p[0] + 1)


def code(token, n):                     # ##c-code with n arguments: the name of a procedure
    if not out:
        header()
    own, text = fresh("code"), text_of(token)
    boxed = "___F64BOX" in text
    out.append("(define-host (%s%s) %s (c %s))" % (own, "".join(" (___ARG%d any)" % (i + 1) for i in range(n)), "double" if boxed else "any",
                                                string("%s;\n%s\nreturn ___RESULT;" % ("double ___RESULT = 0" if boxed else "word ___RESULT = VOID", text))))
    return own


def initialize(token):
    if not out:
        header()
    own = fresh("start")
    out.append("(define-host (%s) void (c %s))" % (own, string(text_of(token) + ";")))
    return "(%s)" % own
