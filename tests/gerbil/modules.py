#!/usr/bin/env python3
"""modules.py out source[:source ...] program-directory module ...: the lines of a program that stand for these modules of an app, which gxc has compiled
for the target js from the source directories into out, and for all that they need. To write after the runtime and std/js. Each source directory has
the gerbil.pkg that names its package.

A module that is only reached by (js-import "./x.ss"), and those that only such modules need, are linked in but do nothing until the first import of
them. The other modules run at start, in the order of their imports. Paths of import-js, and of js-import, are relative to the file that has the form:
the module ids tell which that is (with the package of source/gerbil.pkg), and in the program they become relative to program-directory, where the
program's .wasm and .js files are written.

A file of JavaScript that imports modules of the app gets what they export, as with gerbil-loader: each name, also in camel case, `default' for an
export of that name; a procedure gives a promise. Such a file, and those that import it, are written again into program-directory/tower-js, which goes
with the program; a module of npm that they name is looked for from there. They run after the modules that they import."""
import json
import os
import posixpath
import re
import sys

out, source, directory = sys.argv[1:4]
mains = sys.argv[4:]


def package_of(folder):
    if os.path.exists(os.path.join(folder, "gerbil.pkg")):
        found = re.search(r"\bpackage:\s*([^\s()]+)", open(os.path.join(folder, "gerbil.pkg")).read())
        if found:
            return found.group(1) + "/"
    return ""


sources = [(os.path.abspath(f), package_of(f)) for f in source.split(os.pathsep) if f]


def file_of(module):
    """the source file of a module"""
    found = [os.path.join(folder, module[len(package):] + ".ss") for folder, package in sorted(sources, key=lambda s: -len(s[1]))
             if module.startswith(package)]
    return next((f for f in found if os.path.exists(f)), found[0] if found else os.path.join(sources[0][0], module + ".ss"))


def module_of(file):
    """the module of a source file, or None"""
    for folder, package in sorted(sources, key=lambda s: -len(s[0])):
        if file.startswith(folder + os.sep):
            name = package + file[len(folder) + 1:-3].replace(os.sep, "/")
            if os.path.exists(loader(name)):
                return name
    return None

# In gxc's output a string of a box is written with its quotes escaped
JS_IMPORT = re.compile(r'''import\((\\"|')(\.\.?/[^"'\\]*)\1\)''')
DESCRIPTOR = re.compile(r'"(/\*gerbil-import-js (?:[^"\\]|\\.)*)"')       # of import-js, as it is written
LOAD = re.compile(r'\(load-module "([^"]+)"\)')


def loader(module):
    return os.path.join(out, module + ".scm")


def parts(module):
    """the files with the code of a module, and the modules of the app that it needs"""
    files, needs, seen = [], [], set()

    def visit(name):
        if name in seen or not os.path.exists(loader(name)):
            return                              # std and gerbil are the runtime's business
        seen.add(name)
        text = open(loader(name)).read()
        loads = LOAD.findall(text) if "(load-module " in text[:200] else []
        if not loads:
            files.append((loader(name), text))
        for other in loads:
            if other.split("~")[0] == module:
                visit(other)
            elif os.path.exists(loader(other)) and other not in needs:
                needs.append(other)

    visit(module)
    return files, needs


def imported(module, path):
    """the module that (js-import path) in this module means"""
    found = module_of(os.path.normpath(os.path.join(os.path.dirname(file_of(module)), path)))
    if found:
        return found
    name = posixpath.normpath(posixpath.join(posixpath.dirname(module), path[:-3]))
    if not os.path.exists(loader(name)) and "/" not in module and os.path.exists(loader(posixpath.basename(name))):
        return posixpath.basename(name)         # without a package, a module's id is its file's name alone
    return name


def beside(module, path):
    """the path of import-js, from the program's directory"""
    path, mark, query = path.partition("?")
    return relative(os.path.join(os.path.dirname(file_of(module)), path), directory) + mark + query


def relative(file, folder):
    """the specifier of file for JavaScript in folder"""
    place = os.path.relpath(file, os.path.abspath(folder)).replace(os.sep, "/")
    return place if place.startswith("../") else "./" + place


# ---- Files of JavaScript that import modules of the app
SPECIFIER = re.compile(r'''(?P<before>(?<![\w$.])(?:import\s*\(\s*|(?:import|export)\b[\w$*{}\s,]*?\bfrom\s*|import\s*))(?P<quote>['"])(?P<path>\.\.?/[^'"\n]*)(?P=quote)(?P<after>\s*\))?''')
COMMENT = re.compile(r'''("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`(?:[^`\\]|\\.)*`)|//[^\n]*|/\*.*?\*/''', re.S)


def specifiers(file):
    """the relative imports of a file of JavaScript, without those in comments: (match, the file, dynamic)"""
    code = COMMENT.sub(lambda m: m.group(1) or " " * len(m.group(0)), open(file).read())          # places stay
    for m in SPECIFIER.finditer(code):
        other = os.path.normpath(os.path.join(os.path.dirname(file), m.group("path").partition("?")[0]))
        yield m, other, "(" in m.group("before")


def graph(file, seen=None):
    """of a file of JavaScript and those that it imports: the files, and the modules imported at once and by import()"""
    seen = {} if seen is None else seen
    static, dynamic = [], []
    if file not in seen and os.path.isfile(file) and file.endswith((".js", ".mjs")):
        seen[file] = None
        for _, other, later in specifiers(file):
            if other.endswith(".ss"):
                module = module_of(other)
                if not module:
                    sys.exit("modules.py: %s imports %s, which is not compiled" % (file, other))
                (dynamic if later else static).append(module)
            else:
                _, more, later_more = graph(other, seen)
                static += more
                dynamic += later_more
    return seen, static, dynamic


used = set()                                    # modules that JavaScript gets the exports of
written = {}                                    # file of JavaScript: the one written for it


def rewritten_files(file):
    """files of JavaScript in the graph of file that import a module, or a file that does"""
    files = list(graph(file)[0])
    found = {f for f in files if any(o.endswith(".ss") for _, o, _ in specifiers(f))}
    while True:
        more = {f for f in files if f not in found and any(o in found for _, o, _ in specifiers(f))}
        if not more:
            return found
        found |= more


def camel(name):
    words = re.sub(r"^(.+)\?$", r"is-\1", name).replace("->", "-to-")
    words = [w for w in re.split(r"[^\w$]+|_(?=_)", words) if w]
    result = "".join(w[0].upper() + w[1:] if i else w for i, w in enumerate(words))
    return result if result and not result[0].isdigit() else None


def exports(module):
    """[(name, the name that the program defines it by)]: what gxc wrote of the exports, without macros"""
    text = open(os.path.join(out, module + ".ssi")).read()
    defined = dict(re.findall(r"\(%#define-runtime\s+([^\s()]+)\s+([^\s()]+)", text))
    section = re.search(r"\(%#export((?:\s*\(spec:[^()]*\)|\s*\(import:[^()]*\))*)", text)
    found = []
    for local, name in re.findall(r"\(spec:\s+0\s+([^\s()]+)\s+([^\s()]+)\)", section.group(1) if section else ""):
        if local in defined:
            found.append((name.strip("|"), defined[local]))
    return found


def export_form(module):
    """the form that gives JavaScript the exports of a module, once it has run"""
    return '(##inline-host-statement "(globalThis.tower$exports ||= {})[@scm2host@(@1@)] = Object.fromEntries(@scm2host@(@2@));" %s (vector %s))' % (
        quoted(module), " ".join("(vector %s %s)" % (quoted(name), runtime) for name, runtime in exports(module)))


def place_of(file):
    if file not in written:
        written[file] = os.path.join(os.path.abspath(directory), "tower-js", "%d-%s" % (len(written), os.path.basename(file)))
    return written[file]


def shim(module):
    """the file of JavaScript that stands for a module"""
    place = os.path.join(os.path.abspath(directory), "tower-js", module.replace("/", "-") + ".ss.mjs")
    names = [name for name, _ in exports(module)]
    lines = ["const m = globalThis.tower$exports[%s];" % json.dumps(module)]
    for i, name in enumerate(names):
        other = camel(name)
        free = other and other != name and other not in names and [camel(n) for n in names].count(other) == 1
        lines.append("const _%d = m[%s];" % (i, json.dumps(name)))
        lines.append("export { %s };" % ", ".join("_%d as %s" % (i, json.dumps(n)) for n in ([name, other] if free else [name])))
    os.makedirs(os.path.dirname(place), exist_ok=True)
    open(place, "w").write("\n".join(lines) + "\nexport {};\n")
    return place


def write_javascript(file, rewrite):
    """writes file again, with other specifiers for the modules and for the files that are not written again"""
    text, parts_, at = open(file).read(), [], 0
    here = os.path.dirname(place_of(file))
    for m, other, later in specifiers(file):
        if other.endswith(".ss"):
            module = module_of(other)
            used.add(module)
            to = json.dumps(relative(shim(module), here))
            start = m.start("before") if later else m.start("quote")
            end = m.end() if later else m.end("quote") + 0
            if later:
                if not m.group("after"):
                    sys.exit("modules.py: %s: an import() of a module with more than the path" % file)
                new = "globalThis.tower$gerbil(%s).then(() => import(%s))" % (json.dumps("gerbil:" + module), to)
            else:
                start, end, new = m.start("quote"), m.end("path") + 1, to
        else:
            target = place_of(other) if other in rewrite else other
            start, end = m.start("path"), m.end("path")
            query = m.group("path").partition("?")
            new = relative(target, here) + query[1] + query[2]
        parts_ += [text[at:start], new]
        at = end
    os.makedirs(here, exist_ok=True)
    open(place_of(file), "w").write("".join(parts_) + text[at:])


def js_files(module):
    """(path of import-js, file) of the files that are written again because they import modules"""
    for _, path, _ in descriptors(module):
        if path.startswith(("./", "../")):
            file = os.path.normpath(os.path.join(os.path.dirname(file_of(module)), path.partition("?")[0]))
            if file.endswith((".js", ".mjs")) and os.path.isfile(file) and file in rewritten_files(file):
                yield path, file


def descriptors(module):
    """the descriptors of import-js in this module: (text of the function, path, names)"""
    found = {}
    for _, text in parts(module)[0]:
        for written in DESCRIPTOR.findall(text):
            code = re.sub(r"\\(.)", r"\1", written)
            mark = json.loads(code[len("/*gerbil-import-js "):-len("*/() => false")])
            found[code] = (mark["from"], mark["names"])
    return [(code, path, names) for code, (path, names) in found.items()]


imports = []                                    # one name in program.imports.js for each, in the program


def later_import(module, path, names, file):
    """as static_import, for a file that imports modules: it is imported when the module runs, after them. The function, and the form that imports it"""
    name = "i%d" % len(imports)
    imports.append(name)
    rewrite = rewritten_files(file)
    for f in rewrite:
        place_of(f)
    for f in rewrite:
        write_javascript(f, rewrite)
    text = lambda s: json.dumps(s).replace("*/", "*\\/")
    bindings = '"*": ns' if names == "*" else ", ".join("[%s]: ns[%s]" % (text(n), text(n)) for n in names)
    # The declaration is in the descriptor's place: a text written in a program is one body of it, but that of a form may be two
    load = "/*tower-import\nexport const %s = () => import(%s).then(ns => { (globalThis.tower$dynamic ||= {}).%s = { %s }; });\n*/ () => globalThis.tower$dynamic.%s" % (
        name, text(relative(place_of(file), directory)), name, bindings, name)
    # a call of a function written so waits for the promise that it gives
    call = '((##host-function-memoized (##inline-host-expression "/*host-function*/@1@" \'#&%s)))' % quoted("(() => tower$imported.%s())" % name)
    return load, call


def static_import(path, names):
    """the function that stands for a descriptor: the declaration, in a comment from which tower takes it, and what returns the bindings"""
    name = "i%d" % len(imports)
    imports.append(name)
    text = lambda s: json.dumps(s).replace("*/", "*\\/")          # not to end the comment
    each = [(text(n), "%s_%d" % (name, i)) for i, n in enumerate(names if names != "*" else [])]
    if names == "*":
        declaration, bindings = "import * as %s_ns from %s;" % (name, text(path)), '"*": %s_ns' % name
    else:
        declaration = "import { %s } from %s;" % (", ".join("%s as %s" % e for e in each), text(path)) if each else "import %s;" % text(path)
        bindings = ", ".join("[%s]: %s" % e for e in each)
    return "/*tower-import\n%s\nexport const %s = () => ({ %s });\n*/ tower$imported.%s" % (declaration, name, bindings, name)


def reach(roots, done):
    """the modules that these need and they, each after what it needs, and not those that are done"""
    order = []

    def visit(module):
        if module in done:
            return
        done.add(module)
        for other in parts(module)[1] + [m for _, f in js_files(module) for m in graph(f)[1]]:
            visit(other)
        order.append(module)

    for module in roots:
        if not os.path.exists(loader(module)):
            sys.exit("modules.py: no module %s in %s" % (module, out))
        visit(module)
    return order


def targets(module):
    return [(path, imported(module, path)) for _, text in parts(module)[0] for _, path in JS_IMPORT.findall(text) if path.endswith(".ss")]


sys.setrecursionlimit(10000)
done = set()
start = reach(mains, done)
deferred, look = [], list(start)
while look:
    module = look.pop(0)
    for path, other in targets(module) + [("in JavaScript", m) for _, f in js_files(module) for m in graph(f)[2]]:
        if not os.path.exists(loader(other)):
            print("modules.py: %s imports %s, which is not compiled: the import fails when it runs" % (other, path), file=sys.stderr)
            continue
        more = reach([other], done)
        deferred += more
        look += more


def quoted(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lines(module, late):
    files, needs = parts(module)
    replacements = {}
    before, after = [], []
    for path, other in targets(module):
        replacements['import("%s")' % path] = 'import("gerbil:%s")' % other
        replacements["import('%s')" % path] = 'import("gerbil:%s")' % other
    later = dict(js_files(module))
    for code, path, names in descriptors(module):
        if path in later:
            replacements[code], load = later_import(module, path, names, later[path])
            before.append(load)
        else:
            replacements[code] = static_import(beside(module, path) if path.startswith(("./", "../")) else path, names)
    if module in used:
        after.append(export_form(module))
    if not late and not replacements:
        print("\n".join(before + ["(include %s)" % quoted(name) for name, _ in files] + after))
        return
    print("(%%gambit-module %s %s (%s) (%s)" % (quoted(module), "#t" if late else "#f", " ".join(quoted(n) for n in needs if n in deferred),
                                              " ".join("(%s %s)" % (quoted(a), quoted(b)) for a, b in replacements.items())))
    print("\n".join(before + [text for _, text in files] + after))
    print(")")


# which modules JavaScript imports, before any is written
for m in start + deferred:
    for _, f in js_files(m):
        used.update(graph(f)[1] + graph(f)[2])
dynamic = any(graph(f)[2] for m in start + deferred for _, f in js_files(m))
if any(targets(m) or descriptors(m) for m in start + deferred):
    print('(include "gambit-modules.scm")')
if dynamic:
    print('(##inline-host-statement "globalThis.tower$gerbil = @scm2host@(@1@);" (lambda (id) (%gambit-run-module! (substring id 7 (string-length id)))))')
if any(targets(m) for m in start + deferred) or dynamic:
    print('(##inline-host-statement "globalThis.tower$text.modules = @scm2host@(@1@);" %gambit-run-module!)')
    print("(%%gambit-modules-run! '(%s))" % " ".join(quoted(m) for m in start))
for module in deferred:
    lines(module, True)
for module in start:
    lines(module, False)
