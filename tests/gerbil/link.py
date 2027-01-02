#!/usr/bin/env python3
"""link.py directory module ...: the files that make up these modules and all that they load, each after what it needs. As the loader of Gerbil finds them: x.scm loads
the modules that it imports and at last x~0.scm, which has the code. Gerbil's own (gerbil/...) are not among them."""
import os
import re
import sys

directory, seen = sys.argv[1], set()


def visit(module):
    path = os.path.join(directory, module + ".scm")
    if module in seen or module.startswith("gerbil/"):
        return
    seen.add(module)
    if not os.path.exists(path):
        sys.exit("no module %s in %s" % (module, directory))
    text = open(path).read()
    loads = re.findall(r'\(load-module "([^"]+)"\)', text) if "(load-module " in text[:200] else []
    for x in loads:
        visit(x)
    if not loads:
        print(path)


sys.setrecursionlimit(10000)
for m in sys.argv[2:]:
    visit(m)
