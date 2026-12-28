#!/usr/bin/env python3
"""run.py: does Tower, with --gambit, read source text and treat its special objects and lambda lists as Gambit does?
read.scm asks about how Gambit reads (##names, keywords, #! objects, characters, strings, comments, numbers,
labels, vectors) and lambda.scm about #!optional, #!rest and #!key. Gambit's answers are in read.txt and lambda.txt,
so Gambit is not needed; a question that Gambit refuses (a syntax error stops the whole file) is not in these files.
Accepted differences are in known.txt, as "read N answer" or "lambda N answer": the answer of ours for question N that differs from Gambit's and is accepted.
A difference that is not there is a failure, and so is one that is there and gone. Several seconds.
  run.py                           TOWER: another bin/tower (default ../../bin/tower)
  GAMBIT=directory run.py --ask    asks the Gambit there, with bin/gsc, and writes read.txt and lambda.txt: after a change"""
import os
import re
import resource
import subprocess
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(here + "/../..")
resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
programs = ("read", "lambda")
scratch = os.environ.get("TMPDIR") or os.path.expanduser("~/.cache/tower-scratch/tmp")
os.makedirs(scratch, exist_ok=True)


def answers_of(text):                        # "N answer" lines: number: answer. Lines starting with ; are comments
    out = {}
    for line in text.split("\n"):
        m = re.match(r"^(\d+) (.*)$", line)
        if m:
            out[int(m[1])] = m[2].rstrip()
    return out


def ask(gambit):
    for name in programs:
        with tempfile.TemporaryDirectory(prefix="gambit-mode.", dir=scratch) as tmp:
            open(tmp + "/" + name + ".scm", "w").write(open(here + "/" + name + ".scm").read())
            p = subprocess.run([gambit + "/bin/gsc", "-:i8,f8,-8,~~=" + gambit, "-i", name + ".scm"], cwd=tmp, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
            if p.returncode:
                sys.exit("run.py: Gambit stopped on %s.scm, exit %d: %s" % (name, p.returncode, p.stdout[-2000:].decode(errors="replace")))
            out = answers_of(p.stdout.decode(errors="replace"))
        with open(here + "/" + name + ".txt", "w") as f:
            print(";; What Gambit answers to %s.scm. Written by run.py --ask" % name, file=f)
            for n in sorted(out):
                print("%d %s" % (n, out[n]), file=f)
        print("wrote %s.txt: %d answers" % (name, len(out)))


def source_line(name, n):
    for line in open(here + "/" + name + ".scm"):
        if re.match(r"^\(show %d " % n, line):
            return line.strip()
    return "?"


def check(tower):
    known = {}                                      # (program, number): accepted answer of ours
    if os.path.exists(here + "/known.txt"):
        for line in open(here + "/known.txt"):
            m = re.match(r"^(read|lambda) (\d+) (.*)$", line.rstrip("\n"))
            if m:
                known[m[1], int(m[2])] = m[3]
    total, bad, lines = 0, 0, []
    for name in programs:
        with tempfile.TemporaryDirectory(prefix="gambit-mode.", dir=scratch) as tmp:
            open(tmp + "/" + name + ".scm", "w").write(open(here + "/" + name + ".scm").read())
            try:
                p = subprocess.run([tower, "--gambit", name + ".scm", "-o", "program"], cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
            except (OSError, subprocess.TimeoutExpired) as e:
                return ["Gambit mode: FAILED, tower could not run on %s.scm: %s" % (name, e)], 1
            if p.returncode:
                tail = p.stdout[-2000:].decode(errors="replace")
                return ["%s.scm: tower --gambit: %s" % (name, tail), "Gambit mode: FAILED, tower --gambit could not compile %s.scm" % name], 1
            try:
                r = subprocess.run(["./program"], cwd=tmp, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
                ours = answers_of(r.stdout.decode(errors="replace"))
            except (OSError, subprocess.TimeoutExpired) as e:
                ours = {}
                lines.append("%s.scm: the program did not run: %s" % (name, e))
        gambit = answers_of(open(here + "/" + name + ".txt").read())
        total += len(gambit)
        for n in sorted(gambit):
            ans = ours.get(n, "(no answer)")
            if ans == gambit[n]:
                if (name, n) in known:                      # accepted before, and now the same as Gambit
                    bad += 1
                    lines.append("%s.scm %d: known difference is gone: %s" % (name, n, source_line(name, n)))
                continue
            if known.get((name, n)) == ans:
                continue
            bad += 1
            lines.append("%s.scm %d: %s" % (name, n, source_line(name, n)))
            lines.append("    Gambit: %s" % gambit[n])
            lines.append("    ours:   %s" % ans)
    if bad:
        lines.append("Gambit mode: FAILED, %d of %d differ" % (bad, total))
        return lines, 1
    return ["Gambit mode: ok, %d answers" % total], 0


if "--ask" in sys.argv:
    if not os.environ.get("GAMBIT"):
        sys.exit("run.py: GAMBIT=directory is needed for --ask")
    ask(os.environ["GAMBIT"])
else:
    tower = os.environ.get("TOWER", root + "/bin/tower")
    out, status = check(tower)
    print("\n".join(out))
    sys.exit(status)
