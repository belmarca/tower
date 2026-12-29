#!/usr/bin/env python3
"""modules.py out source program-directory module ...: the lines of a program that stand for these modules of an app, which gxc has compiled for the
target js from the directory source into out, and for all that they need. To write after the runtime and std/js.

A module that is only reached by (js-import "./x.ss"), and those that only such modules need, are linked in but do nothing until the first import of
them. The other modules run at start, in the order of their imports. Paths of import-js, and of js-import, are relative to the file that has the form:
the module ids tell which that is (with the package of source/gerbil.pkg), and in the program they become relative to program-directory, where the
program's .wasm and .js files are written."""
import json
import os
import posixpath
import re
import sys

out, source, directory = sys.argv[1:4]
mains = sys.argv[4:]
package = ""
if os.path.exists(os.path.join(source, "gerbil.pkg")):
    found = re.search(r"\bpackage:\s*([^\s()]+)", open(os.path.join(source, "gerbil.pkg")).read())
    package = found.group(1) + "/" if found else ""

# In gxc's output a string of a box is written with its quotes escaped
JS_IMPORT = re.compile(r'import\(\\"(\.\.?/[^"\\]*)\\"\)')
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
    name = posixpath.normpath(posixpath.join(posixpath.dirname(module), path[:-3]))
    if not os.path.exists(loader(name)) and "/" not in module and os.path.exists(loader(posixpath.basename(name))):
        return posixpath.basename(name)         # without a package, a module's id is its file's name alone
    return name


def beside(module, path):
    """the path of import-js, from the program's directory"""
    inside = module[len(package):] if module.startswith(package) else module
    path, mark, query = path.partition("?")
    place = os.path.relpath(os.path.join(os.path.abspath(source), posixpath.dirname(inside), path), os.path.abspath(directory)).replace(os.sep, "/")
    return (place if place.startswith("../") else "./" + place) + mark + query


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
        for other in parts(module)[1]:
            visit(other)
        order.append(module)

    for module in roots:
        if not os.path.exists(loader(module)):
            sys.exit("modules.py: no module %s in %s" % (module, out))
        visit(module)
    return order


def targets(module):
    return [(path, imported(module, path)) for _, text in parts(module)[0] for path in JS_IMPORT.findall(text) if path.endswith(".ss")]


sys.setrecursionlimit(10000)
done = set()
start = reach(mains, done)
deferred, look = [], list(start)
while look:
    for path, other in targets(look.pop(0)):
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
    for path, other in targets(module):
        replacements['import("%s")' % path] = 'import("gerbil:%s")' % other
    for code, path, names in descriptors(module):
        replacements[code] = static_import(beside(module, path) if path.startswith(("./", "../")) else path, names)
    if not late and not replacements:
        for name, _ in files:
            print("(include %s)" % quoted(name))
        return
    print("(%%gambit-module %s %s (%s) (%s)" % (quoted(module), "#t" if late else "#f", " ".join(quoted(n) for n in needs if n in deferred),
                                              " ".join("(%s %s)" % (quoted(a), quoted(b)) for a, b in replacements.items())))
    for _, text in files:
        print(text)
    print(")")


if any(targets(m) or descriptors(m) for m in start + deferred):
    print('(include "gambit-modules.scm")')
if any(targets(m) for m in start + deferred):
    print('(##inline-host-statement "globalThis.tower$text.modules = @scm2host@(@1@);" %gambit-run-module!)')
    print("(%%gambit-modules-run! '(%s))" % " ".join(quoted(m) for m in start))
for module in deferred:
    lines(module, True)
for module in start:
    lines(module, False)
