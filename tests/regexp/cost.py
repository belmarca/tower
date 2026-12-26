#!/usr/bin/env python3
"""What a constant pattern costs when we compile: CPU time of Tower and of gcc, and bytes of machine code, beyond a
program that has a trivial procedure in its place. With the usual separate
compilation. The least of 7 runs. For the table in docs/REGEXP.md."""
import os, resource, shutil, subprocess, tempfile
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

top = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
patterns = [("a word", "ERROR"), ("a date with groups", "([0-9]+)-([0-9]+)-([0-9]+)"),
            ("an address", "[a-z0-9._-]+@[a-z0-9.-]+[.][a-z]{2,4}"),
            ("ten words", "January|February|March|April|May|June|July|August|September|October"),
            ("a URL with groups", "(https?)://([^/ ]+)(/[^ ?]*)?([?][^ ]*)?")]
def cpu(command, cache=None):
    def once():
        if cache: shutil.rmtree(cache, ignore_errors=True); os.mkdir(cache)      # or nothing is compiled again
        before = resource.getrusage(resource.RUSAGE_CHILDREN)
        subprocess.run(command, check=True, stdout=subprocess.DEVNULL)
        after = resource.getrusage(resource.RUSAGE_CHILDREN)
        return after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime
    return min(once() for _ in range(7))
with tempfile.TemporaryDirectory() as directory:
    os.environ["TOWER_CACHE"] = cache = directory + "/cache"
    def costs(rx):
        name = directory + "/x"
        open(name + ".scm", "w").write('(include-library "regexp")\n(define rx %s)\n(print (rx (car (command-line)) 0))\n' % rx)
        ours = cpu([top + "/bin/tower", "-c", name + ".scm", "-o", name + ".c"], cache)
        build = cpu([top + "/bin/tower", name + ".scm", "-o", name], cache)
        return ours, build - ours, int(subprocess.run(["size", name], capture_output=True, text=True).stdout.split("\n")[1].split()[0])
    subprocess.run([top + "/bin/tower", "--archive", "plain"], stdout=subprocess.DEVNULL, check=True)      # the library, once
    base = costs("(lambda (s i) (if (= i (string-length s)) #f (vector s i i)))")
    print("| | Tower, s | gcc, s | KB |\n|---|---:|---:|---:|")
    for name, p in patterns + [("known only at run time", None)]:
        c = costs('(regexp "%s")' % p if p else '(regexp (string-append "a" (car (command-line))))')
        print("| %s%s | %.2f | %.2f | %.1f |" % (name, ": `%s`" % p.replace("|", "\\|") if p else "",
                                                c[0] - base[0], c[1] - base[1], (c[2] - base[2]) / 1000), flush=True)
    print("the trivial program: %.2f s, %.2f s, %.0f KB" % (base[0], base[1], base[2] / 1000))
