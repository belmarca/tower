#!/usr/bin/env python3
"""modules.py [--std directory] [--files program [--merge bytes]] out source program-directory module ...: the lines of a program that stand for these modules of an app, which gxc has compiled for the
target js from the directory source into out, and for all that they need. To write after the runtime and std/js.

A module that is only reached by (js-import "./x.ss"), and those that only such modules need, are linked in but do nothing until the first import of
them. The other modules run at start, in the order of their imports. Paths of import-js, and of js-import, are relative to the file that has the form:
the module ids tell which that is (with the package of source/gerbil.pkg), and in the program they become relative to program-directory, where the
program's .wasm and .js files are written.

With --std, the directory of std's modules, we link those too: the caller writes only Gerbil's runtime before our lines, and not (gerbil-runtime-init!).
Those that only an import needs do nothing until then, as those of the app. Without it, std is the caller's, and it starts with the program.

With --files, what only imports need goes into files of its own: we write program.files, the assignment for the compiler (--files),
    file NAME                      a file, program.NAME.wasm
    unit ID NAME                   the module ID is in that file: what stands in (%gambit-unit "ID" ...)
and program.files.json, {"modules": {ID: [NAME ...]}}: what an import of ID needs, for a page that asks for them with the program. The modules that the
same imports need are one file; a file of several imports that is smaller than --merge bytes of source (30000) goes with the one most alike."""
import json
import os
import posixpath
import re
import sys

options = {}
while len(sys.argv) > 2 and sys.argv[1].startswith("--"):
    options[sys.argv[1]] = sys.argv[2]
    del sys.argv[1:3]
out, source, directory = sys.argv[1:4]
mains = sys.argv[4:]
std, files_of = options.get("--std"), options.get("--files")
package = ""
if os.path.exists(os.path.join(source, "gerbil.pkg")):
    found = re.search(r"\bpackage:\s*([^\s()]+)", open(os.path.join(source, "gerbil.pkg")).read())
    package = found.group(1) + "/" if found else ""

# In gxc's output a string of a box is written with its quotes escaped
JS_IMPORT = re.compile(r'import\((?:\\"|\')(\.\.?/[^"\'\\]*)(?:\\"|\')\)')
DESCRIPTOR = re.compile(r'"(/\*gerbil-import-js (?:[^"\\]|\\.)*)"')       # of import-js, as it is written
LOAD = re.compile(r'\(load-module "([^"]+)"\)')


def loader(module):
    path = os.path.join(out, module + ".scm")
    if std and not os.path.exists(path) and not module.startswith("gerbil/"):
        return os.path.join(std, module + ".scm")
    return path


def parts(module):
    """the files with the code of a module, and the modules of the app that it needs"""
    files, needs, seen = [], [], set()

    def visit(name):
        if name in seen or not os.path.exists(loader(name)):
            return                              # gerbil is the runtime's business, and std without --std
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
start = reach((["std/js"] if std else []) + mains, done)
deferred, look = [], list(start)
while look:
    for path, other in targets(look.pop(0)):
        if not os.path.exists(loader(other)):
            print("modules.py: %s imports %s, which is not compiled: the import fails when it runs" % (other, path), file=sys.stderr)
            continue
        more = reach([other], done)
        deferred += more
        look += more


# ---- Which file a module that only imports need is in (--files)
def closure(root):
    """the modules that an import of root needs and that the start has not"""
    seen, stack = set(), [root]
    while stack:
        m = stack.pop()
        if m not in seen and m not in start and os.path.exists(loader(m)):
            seen.add(m)
            stack += parts(m)[1]
    return seen


def assign(smallest):
    """module -> file, and imported module -> files"""
    roots = []
    for m in start + deferred:
        for _, other in targets(m):
            if other not in roots and other not in start and os.path.exists(loader(other)):
                roots.append(other)
    needs = {r: closure(r) for r in roots}
    users = {}
    for r, ms in needs.items():
        for m in ms:
            users.setdefault(m, set()).add(r)
    groups = {}                                 # the imports that need them -> modules
    for m in deferred:
        if m in users:
            groups.setdefault(frozenset(users[m]), []).append(m)
    size = lambda g: sum(len(text) for m in groups[g] for _, text in parts(m)[0])
    while True:
        several = [g for g in groups if len(g) > 1]
        small = [g for g in several if size(g) < smallest]
        if not small or len(several) < 2:
            break
        g = min(small, key=lambda g: (size(g), sorted(g)))
        o = min((o for o in several if o != g), key=lambda o: (len(o ^ g), -size(o), sorted(o)))
        modules = groups.pop(g) + groups.pop(o)
        groups[g | o] = groups.pop(g | o, []) + modules
    names, taken = {}, set()
    for g in sorted(groups, key=lambda g: (len(g), sorted(g))):
        base = re.sub(r"[^a-z0-9]+", "-", min(g).lower()).strip("-") if len(g) == 1 else "shared"
        name, n = base if len(g) == 1 else "shared-1", 1
        while name in taken:
            n += 1
            name = "%s-%d" % (base, n)
        taken.add(name)
        names[g] = name
    unit = {m: names[g] for g, ms in groups.items() for m in ms}
    return unit, {r: sorted({unit[m] for m in needs[r]}) for r in roots}


unit, root_files = assign(int(options.get("--merge", 30000))) if files_of else ({}, {})


def quoted(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lines(module, late):
    files, needs = parts(module)
    replacements = {}
    for path, other in targets(module):
        replacements['import("%s")' % path] = 'import("gerbil:%s")' % other
        replacements["import('%s')" % path] = 'import("gerbil:%s")' % other
    for code, path, names in descriptors(module):
        replacements[code] = static_import(beside(module, path) if path.startswith(("./", "../")) else path, names)
    if not late and not replacements:
        for name, _ in files:
            print("(include %s)" % quoted(name))
        return
    print("(%%gambit-module %s %s (%s) (%s)" % (quoted(module), quoted(module) if late and module in unit else "#t" if late else "#f", " ".join(quoted(n) for n in needs if n in deferred),
                                              " ".join("(%s %s)" % (quoted(a), quoted(b)) for a, b in replacements.items())))
    for _, text in files:
        print(text)
    print(")")


if any(targets(m) or descriptors(m) for m in start + deferred):
    print('(include "gambit-modules.scm")')
if any(targets(m) for m in start + deferred):
    print('(##inline-host-statement "globalThis.tower$text.modules = @scm2host@(@1@);" %gambit-run-module!)')
    print("(%%gambit-modules-run! '(%s))" % " ".join(quoted(m) for m in start))
if std:
    print("(gerbil-runtime-init! '(%s \"gerbil/runtime\"))" % " ".join(quoted(m) for m in start if m.startswith("std/")))
if files_of:
    if any(targets(m) for m in start + deferred):
        print("(set! %gambit-load-file (lambda (name) (%gambit-wasm-load-file (string->utf8 name))))")
        for root, names in root_files.items():
            print("(%%gambit-files! %s '(%s))" % (quoted(root), " ".join(quoted(f) for f in names)))
    with open(files_of + ".files", "w") as f:
        f.write("".join("file %s\n" % n for n in sorted(set(unit.values()))) + "".join("unit %s %s\n" % e for e in sorted(unit.items())))
    with open(files_of + ".files.json", "w") as f:
        json.dump({"modules": root_files}, f, indent=1)
for module in deferred:
    lines(module, True)
for module in start:
    lines(module, False)
