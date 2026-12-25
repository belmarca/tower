#!/usr/bin/env python3
"""Compare complex numbers with those of Python, on random ones.

    complex.py seed count command ...

The command runs complex.scm; it may also be that of another Scheme, to check this file. Exact results must be equal
to those computed with Fractions, others nearly so to those of cmath.
"""
import cmath, math, random, re, subprocess, sys
from fractions import Fraction

seed, count, command = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3:]
R = random.Random(seed)

class Exact:                            # x + yi
    def __init__(self, x, y): self.x, self.y = Fraction(x), Fraction(y)
    def __add__(a, b): return Exact(a.x + b.x, a.y + b.y)
    def __sub__(a, b): return Exact(a.x - b.x, a.y - b.y)
    def __mul__(a, b): return Exact(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x)
    def __truediv__(a, b):
        d = b.x * b.x + b.y * b.y
        return a * Exact(b.x / d, -b.y / d)
    def __eq__(a, b): return a.x == b.x and a.y == b.y
    def zero(self): return self.x == 0 and self.y == 0

def part():
    return R.choice([0, 1, -1, R.randrange(-9, 10), R.randrange(-2**70, 2**70), Fraction(R.randrange(-99, 100), R.randrange(1, 50))])
def text(z):
    if isinstance(z, Exact): x, y = str(z.x), str(z.y) if z.y else ''
    else: x, y = repr(z.real), repr(z.imag)
    return x + (y if y == '' or y[0] in '+-' else '+' + y) + ('i' if y else '')
def parse(s):
    if not s.endswith('i'): x, y = s, '0'
    else:
        at = [m.start() for m in re.finditer(r'(?<!e)[+-]', s)][-1:]
        if not at: raise ValueError(s)
        x, y = s[:at[0]] or '0', s[at[0]:-1]
        if y in ('+', '-'): y += '1'
    if re.search(r'[.n]', x + y):
        n = lambda t: float(Fraction(t)) if '/' in t else float(t.replace('inf.0', 'inf').replace('nan.0', 'nan'))
        return complex(n(x), n(y))
    return Exact(x, y)

questions, answers = [], []
def ask(op, texts, answer): questions.append(' '.join([op] + texts)); answers.append(answer)
def as_complex(z): return complex(float(z.x), float(z.y)) if isinstance(z, Exact) else complex(z)

def inexact():
    f = lambda: R.choice([R.uniform(-3, 3), R.uniform(-3, 3), R.uniform(-.01, .01), R.uniform(-15, 15), R.choice([.5, -1., 2.])])
    return complex(f(), f())
FUNCTIONS = dict(sqrt=cmath.sqrt, exp=cmath.exp, log=cmath.log, sin=cmath.sin, cos=cmath.cos, tan=cmath.tan, asin=cmath.asin,
                 acos=cmath.acos, atan=cmath.atan, magnitude=abs, angle=cmath.phase, polar=lambda z: z, text=lambda z: z,
                 square=lambda z: z * z, negate=lambda z: -z)
def power_sum(z): return z + z**2 + z**3 + z**4 + z**5
def mixed(z): return ((((.5 * 2 + z) * 2) + z) * 2) + z
for _ in range(count):
    a, b = Exact(part(), part()), Exact(part(), part())
    for op, r in ('+', a + b), ('-', a - b), ('*', a * b): ask(op, [text(a), text(b)], r)
    if not b.zero(): ask('/', [text(a), text(b)], a / b)
    n, r = R.randrange(0, 6), Exact(1, 0)
    for _ in range(n): r = r * a
    ask('expt', [text(a), str(n)], r)
    ask('sqrt', [text(a * a)], a if a.x > 0 or a.x == 0 and a.y >= 0 else Exact(0, 0) - a)
    ask('radix', [text(a)], a)
    ask('text', [text(a)], a)
    z, w = inexact(), inexact()
    for op, r in ('+', z + w), ('-', z - w), ('*', z * w), ('/', z / w), ('expt', cmath.exp(w * cmath.log(z))): ask(op, [text(z), text(w)], r)
    ask('*', [text(z), text(a)], z * as_complex(a))
    for op, f in FUNCTIONS.items(): ask(op, [text(z)], f(z))
    ask('power-sum', [text(z)], power_sum(z)); ask('mixed', [text(z)], mixed(z))
    # Real arguments
    x, y = z.real, w.real
    for op in 'sqrt', 'log', 'square': ask(op, [repr(x)], FUNCTIONS[op](complex(x, 0.)))
    for op in 'asin', 'acos': ask(op, [repr(x)], FUNCTIONS[op](complex(x, -0. if x > 0 else 0.)))
    if abs(x) != 1: ask('atan', [f'{x:+}i'], cmath.atan(complex(math.copysign(0., x), x)))
    ask('expt', [repr(x), repr(y)], cmath.exp(y * cmath.log(x)))
    ask('root-and-add', [repr(x), repr(y)], cmath.sqrt(x) + 1 + 2 * cmath.sqrt(y))
    ask('power-sum', [f'{x:+}i'], power_sum(complex(0, x))); ask('mixed', [f'{x:+}i'], mixed(complex(0, x)))
    ask('power-sum', [repr(x)], power_sum(complex(x))); ask('mixed', [repr(x)], mixed(complex(x)))

run = subprocess.run(command, input='\n'.join(questions) + '\n', capture_output=True, text=True)
lines = run.stdout.splitlines()
wrong = 0
def right(got, wanted):
    if isinstance(wanted, Exact): return isinstance(got, Exact) and got == wanted
    got = as_complex(got)
    # What cancels makes the error larger than that of one operation.
    return got == wanted or abs(got - wanted) <= 1e-11 * max(1, abs(wanted))
for q, line, wanted in zip(questions, lines, answers):
    try: ok = right(parse(line), wanted)
    except ValueError: ok = False
    if not ok:
        wrong += 1
        if wrong <= 20: print(f'{q}\n  expected {text(wanted) if isinstance(wanted, (Exact, complex)) else wanted}\n  got      {line}')
if len(lines) != len(questions): print(f'{len(lines)} answers to {len(questions)} questions:', run.stderr[-500:]); wrong += 1
print(f'complex numbers, seed {seed}: {len(questions)} questions, {wrong} wrong')
sys.exit(wrong > 0)
