#!/usr/bin/env python3
"""The bounds that docs/REGEXP.md gives, for a pattern with exponentially many states: compiling it takes about as long as
compiling another one, and at run time memory does not grow with the text. usage: limits.py directory"""
import os, resource, subprocess, sys
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

top = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
def cpu(command):
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    out = subprocess.run(command, check=True, capture_output=True, text=True, timeout=100).stdout
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    return after.ru_utime - before.ru_utime, out
tower, program = top + "/bin/tower", sys.argv[1] + "/limits"
simple = program + "-simple.scm"
open(simple, "w").write('(include-library "regexp")\n(define rx (regexp (car (command-line))))\n(print (rx "b" 0))\n')
seconds = min(cpu([tower, "-c", simple, "-o", program + ".c"])[0] for _ in range(2))
more = min(cpu([tower, "-c", top + "/tests/regexp/limits.scm", "-o", program + ".c"])[0] for _ in range(2)) - seconds
cpu([tower, top + "/tests/regexp/limits.scm", "-o", program])
def memory(n):                           # in MB, of the program alone
    code = ("import resource, subprocess, sys; r = subprocess.run(sys.argv[1:], capture_output=True, text=True); "
            "print(r.stdout.strip(), resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss // 1024)")
    out = subprocess.run([sys.executable, "-c", code, program, str(n)], capture_output=True, text=True, timeout=100,
                         env=dict(os.environ, TOWER_CORES="1")).stdout.split()
    assert out[0] == "#f", out
    return int(out[1])
small, large = memory(1000), memory(30000)
good = more < 1 and large - small < 40
print("too many states: %s (%.2f s more to compile, %d MB, %d MB for a long text)" % ("ok" if good else "FAILED", more, small, large))
sys.exit(0 if good else 1)
