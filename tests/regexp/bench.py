#!/usr/bin/env python3
"""Regular expressions compared with C: instructions for each byte of the text, and seconds.

usage: bench.py      it takes some minutes; see docs/REGEXP.md

The text is a log of 4 MB, always the same; we look for all matches, one after the other. What is done once, as
starting and compiling a pattern, does not count. Instructions of ours are counted by tools/count-blocks for all of the text,
less those for none; those of the C libraries, which it does not see, one by one by tools/count-instructions: for the
first 50000 bytes less those for the first 10000. Seconds are CPU time for all of the text, the least of 5 runs, less that of a
run on 0 bytes.

  constant    (regexp "...")
  string      the same, but known only at run time
  backtrack   the small matcher in examples/languages/regexp.scm, for a constant, which looks for one character
              after the other by trying each way
  glibc       regcomp and regexec
  pcre2       version 2 of the library that Perl's syntax comes with; pcre2-jit: with its compiler to machine
              code. If the library is there; we declare what we need ourselves
"""
import os, random, resource, subprocess, sys
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

top = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
build = os.path.join(top, "build/regexp"); os.makedirs(build, exist_ok=True)
log = build + "/log.txt"

def make_log():
    r = random.Random(1)
    words = ("request served from cache user session opened closed retry connection reset by peer upstream took ms "
             "bytes written index rebuilt queue length").split()
    levels = ["INFO"] * 20 + ["DEBUG"] * 10 + ["WARN"] * 2 + ["ERROR"]
    size, lines = 0, []
    while size < 4000000:
        line = "2026-%02d-%02dT%02d:%02d:%02d.%03d %s [worker-%d] %s id=%d %s\n" % (
            r.randint(1, 12), r.randint(1, 28), r.randint(0, 23), r.randint(0, 59), r.randint(0, 59), r.randint(0, 999),
            r.choice(levels), r.randint(1, 64), " ".join(r.choice(words) for _ in range(r.randint(4, 12))),
            r.randint(1, 10**7),
            r.choice(["", "", "", "timeout after 30 s", "disk full",
                      "from 10.%d.%d.%d" % (r.randint(0, 255), r.randint(0, 255), r.randint(0, 255))]))
        lines.append(line); size += len(line)
    text = "".join(lines)
    open(log, "w").write(text); open(log + ".short", "w").write(text[:50000])

patterns = [("a word", "ERROR"), ("a date", "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"),
            ("a date, with groups", "([0-9]+)-([0-9]+)-([0-9]+)"),
            ("one of four words", "ERROR|WARN|timeout|disk full"), ("two things in a line", "id=[0-9]+ .*full")]

COUNT = """
(define text (let ((s (read-file (cadr (command-line))))) (substring s 0 (min (string-length s) (string->number (caddr (command-line)))))))
(print (let loop ((i 0) (n 0)) (let ((end (find text i))) (if end (loop end (+ n 1)) n))))
"""
def tower(name, kind, pattern):
    head = '(include-library "regexp")\n(define rx (regexp %s))\n(define (find s i) (let ((m (rx s i))) (and m (match-end m))))'
    text = {"constant": head % ('"%s"' % pattern), "string": head % "(car (command-line))",
            "backtrack": '(include "%s/examples/languages/regexp.scm")\n(define-regexp find "%s")' % (top, pattern)}[kind]
    path = "%s/%s-%s" % (build, kind, name.replace(" ", "-").replace(",", ""))
    open(path + ".scm", "w").write(text + COUNT)
    subprocess.run([top + "/bin/tower", "--whole", path + ".scm", "-o", path], check=True)
    subprocess.run([top + "/tools/count-blocks", "-o", path + "-counting", path + ".scm"], check=True)
    return [path, pattern, log]

def instructions(command):
    ours = not command[0].endswith("/c")
    counter = top + "/build/count-instructions"
    if not ours and not os.path.exists(counter):
        subprocess.run(["gcc", "-O2", top + "/tools/count-instructions.c", "-o", counter], check=True)
    def count(n):
        c = [command[0] + "-counting"] + command[1:] if ours else [counter] + command[:-1] + [log + ".short"]
        r = subprocess.run(c + [str(n)], env=dict(os.environ, TOWER_CORES="1"), capture_output=True, text=True)
        return int(r.stderr.split("\n")[-2])
    return (count(10**9) - count(0)) / os.path.getsize(log) if ours else (count(50000) - count(10000)) / 40000

def seconds(command):
    def once(n):
        before = resource.getrusage(resource.RUSAGE_CHILDREN)
        out = subprocess.run(command + [str(n)], env=dict(os.environ, TOWER_CORES="1"), capture_output=True, text=True).stdout
        after = resource.getrusage(resource.RUSAGE_CHILDREN)
        return after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime, out.strip()
    runs = [once(10**9) for _ in range(5)]
    return min(runs)[0] - min(once(0)[0] for _ in range(5)), runs[0][1]

if __name__ == "__main__":
    os.sched_setaffinity(0, {max(os.sched_getaffinity(0))})       # or each step waits for the scheduler
    make_log()
    engines = ["constant", "string", "backtrack", "glibc"]
    library = "/usr/lib/x86_64-linux-gnu/libpcre2-8.so.0"
    if os.path.exists(library): engines += ["pcre2", "pcre2-jit"]
    subprocess.run(["gcc", "-O2", top + "/tests/regexp/bench.c", "-o", build + "/c", library], check=True)
    print("| | matches | " + " | ".join(engines) + " |\n|---|---:|" + "---:|" * len(engines), flush=True)
    for name, pattern in patterns:
        row, counts = [], set()
        for e in engines:
            c = [build + "/c", e, pattern, log] if e in ("glibc", "pcre2", "pcre2-jit") else tower(name, e, pattern)
            s, found = seconds(c)
            counts.add(found)
            row.append("%.1f (%.3f)" % (instructions(c), s))
        print("| %s: `%s` | %s | %s |" % (name, pattern.replace("|", "\\|"), " or ".join(counts), " | ".join(row)), flush=True)
