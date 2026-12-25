#!/usr/bin/env python3
"""Random loops over vectors and integers, with first values, bounds and steps near the ends of what fits: does the
compiler (src/facts.scm) leave out a test for overflow or for an index that was needed?

    ranges.py [--first N] [--count N] [--procedures N] [--r7rs] [--keep] [--limit SECONDS]

Each program has some procedures, called with several arguments each. In the core language, the seed runs it, too, and
must agree in each value and each error. With --r7rs, integers have any size, and Gambit (gsi) must agree in the
values, and in whether there is an error. A program that shows a difference stays in build/ranges/.
"""
import argparse, os, random, sys

from limited import run, stop_all_on_signals

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.realpath(__file__)), "..", "..", ".."))
G = 2 ** 60 - 1                                 # the greatest fixnum
NUMBERS = [0, 1, 2, 3, 4, 5, 7, -1, -2, G, G - 1, G - 2, -G - 1, -G, 2 ** 59, -2 ** 59, 2 ** 48 - 1, 2 ** 48, 2 ** 56, 2 ** 56 + 1, 2 ** 30, 2 ** 31]


class Procedure:
    def __init__(self, r, name, r7rs):
        self.r, self.name, self.r7rs, self.count, self.loops = r, name, r7rs, 0, 0
        self.text = f"(define ({name} v w a b)\n  {self.tail(['a', 'b'], 3, [])})"

    def new(self):
        self.count += 1
        return f"x{self.count}"

    def atom(self, vs):
        r = self.r
        k = r.random()
        if k < .7: return r.choice(vs[-5:] if r.random() < .7 else vs)
        if k < .9: return str(r.choice([0, 1, 1, 2, 3, -1, 8]))
        if k < .97: return f"(vector-length {r.choice('vvw')})"
        return str(r.choice(NUMBERS))

    def expression(self, vs, depth=1):
        r = self.r
        if depth and r.random() < .3: a, b = self.expression(vs, depth - 1), self.atom(vs)
        else: a, b = self.atom(vs), self.atom(vs)
        k = r.random()
        if k < .3: return f"(+ {a} {r.choice(['1', '1', '2', b])})"
        if k < .55: return f"(- {a} {r.choice(['1', '1', '2', b])})"
        if k < .75: return f"(vector-ref {r.choice('vvw')} {a})"
        if k < .8: return f"(* {a} {r.choice(['2', '3', b])})"
        if k < .87: return f"(remainder {a} {r.choice(['3', '4', b])})"
        if k < .92: return f"(quotient {a} {r.choice(['2', '3', b])})"
        if self.r7rs or k < .94: return a
        return r.choice([f"(bitwise-and {a} {r.choice(['3', '7', b])})", f"(bitwise-or {a} {b})", f"(bitwise-xor {a} {b})", f"(wrap+ {a} {b})",
                         f"(shift-right {a} 1)", f"(shift-left {a} 2)", f"(wrap* {a} {b})"])

    def test(self, vs):
        r = self.r
        t = f"({r.choice(['<', '<', '<', '<=', '=', '=', '>', '>='])} {self.atom(vs)} {self.atom(vs)})"
        if r.random() < .25: t = f"({r.choice(['and', 'or'])} {t} ({r.choice(['<', '<=', '>='])} {self.atom(vs)} {self.atom(vs)}))"
        return f"(not {t})" if r.random() < .1 else t

    def tail(self, vs, depth, loops):           # loops: (name, number of variables, fuel)
        r = self.r
        k = r.random()
        if depth <= 0 or k < .1:
            if loops and r.random() < .8:
                name, n, fuel = r.choice(loops)
                args = [self.atom(vs) if r.random() < .3 else f"({r.choice('++-')} {r.choice(vs)} 1)" if r.random() < .6 else self.expression(vs) for _ in range(n)]
                return f"(if (= {fuel} 0) (list {' '.join(vs[-4:])}) ({name} {' '.join(args)} (- {fuel} 1)))"
            return f"(list {' '.join(vs[-4:])})"
        if k < .45:
            x = self.new()
            return f"(let (({x} {self.expression(vs)}))\n  {self.tail(vs + [x], depth - (r.random() < .5), loops)})"
        if k < .75 or self.loops >= 3:
            return f"(if {self.test(vs)}\n  {self.tail(vs, depth - 1, loops)}\n  {self.tail(vs, depth - 1, loops)})"
        self.loops += 1
        name, params, fuel = f"loop{self.loops}", [self.new() for _ in range(r.randint(1, 3))], f"k{self.loops}"
        inits = [r.choice(["0", "0", "1", "(- (vector-length v) 1)", "(vector-length v)", self.atom(vs), self.expression(vs)]) for _ in params]
        return (f"(let {name} ({' '.join(f'({p} {i})' for p, i in zip(params, inits))} ({fuel} {r.choice([3, 6, 9])}))\n"
                f"  (if {self.test(params + vs[:2] + params)}\n  {self.tail(vs + params, max(depth, 2) - 0, loops + [(name, len(params), fuel)])}\n  {self.tail(vs + params, depth - 1, loops)}))")


CORE = """(define (attempt f) (try f (lambda (c) (list 'error (condition-kind c) (condition-irritants c)))))
"""
R7RS = """(import (scheme base) (scheme write))
(define (attempt f) (call-with-current-continuation (lambda (k) (with-exception-handler (lambda (c) (k 'error)) f))))
"""


def program(number, procedures, r7rs):
    r = random.Random(f"{number} {r7rs}")
    parts = [R7RS if r7rs else CORE]
    vector = lambda: "(vector " + " ".join(str(r.choice(NUMBERS[:9] if r.random() < .8 else NUMBERS)) for _ in range(r.choice([0, 1, 3, 4, 6]))) + ")"
    for i in range(procedures):
        p = Procedure(r, f"f{i}", r7rs)
        parts.append(p.text)
        parts += [f"(write (list {i} {j} (attempt (lambda () (f{i} {vector()} {vector()} {r.choice(NUMBERS)} {r.choice(NUMBERS)})))))\n(newline)" for j in range(8)]
    return "\n".join(parts) + "\n"


def output(command, limit, environment=None, must_end=True):
    status, out, err = run(command, limit, 2000, env=environment)
    if must_end and isinstance(status, str):       # that says nothing about the compiler's facts
        sys.exit(f"ranges.py: stopped ({status}): {' '.join(command)}")
    text = out.decode("utf-8", "replace")
    return text + (f"status {status} " + err.decode("utf-8", "replace")[-500:] if status else "")


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--first", type=int, default=0)
    a.add_argument("--count", type=int, default=5)
    a.add_argument("--procedures", type=int, default=150)
    a.add_argument("--r7rs", action="store_true")
    a.add_argument("--keep", action="store_true")
    a.add_argument("--limit", type=int, default=600, help="seconds for each compilation and each run")
    a = a.parse_args()
    stop_all_on_signals()
    directory = os.path.join(ROOT, "build", "ranges")
    os.makedirs(directory, exist_ok=True)
    bad = checked = errors = 0
    for number in range(a.first, a.first + a.count):
        base = os.path.join(directory, f"{'r7rs-' if a.r7rs else ''}{number}")
        with open(base + ".scm", "w") as f:
            f.write(program(number, a.procedures, a.r7rs))
        if a.r7rs:
            wanted = output(["gsi", "-:r7rs", base + ".scm"], a.limit)
        else:
            with open(base + ".seed.scm", "w") as f:
                f.write(f'(include "{ROOT}/lib/all.scm")\n(include "{number}.scm")\n')
            wanted = output([os.path.join(ROOT, "build", "seed"), base + ".seed.scm"], a.limit)
        environment = {"OPT": "-O1", **os.environ, "TOWER_CORES": "1"}
        built = output([os.path.join(ROOT, "bin", "tower"), base + ".scm", "-o", base], a.limit, environment)
        got = output([base], a.limit, environment, must_end=False) if os.path.exists(base) else built
        if got != wanted:
            bad += 1
            print(f"{base}.scm:")
            differences = [(w, g) for w, g in zip(wanted.split("\n"), got.split("\n")) if w != g]
            for w, g in differences[:3]:
                print(f"  wanted {w[:300]}\n  got    {g[:300]}")
            if not differences: print("  one stops earlier:", wanted[-200:], got[-200:])
        checked += wanted.count("\n")
        errors += wanted.count("error")
        for end in ("", ".seed.scm") + (() if a.keep or got != wanted else (".scm",)):
            if os.path.exists(base + end): os.remove(base + end)
    print(f"{checked} calls, {errors} of them errors, {bad} programs with differences")
    return bad > 0


if __name__ == "__main__":
    sys.exit(main())
