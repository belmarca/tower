#!/usr/bin/env python3
"""Compare exact arithmetic with that of Python, on random numbers of all sizes.

    compare.py calculator seed count [largest]

calculator is calculator.scm or calculator-r7rs.scm, compiled. Sizes are chosen around those where another
algorithm takes over, and values around powers of 2 and 2^60, the base of our digits.
"""
import math, random, subprocess, sys
from fractions import Fraction

sys.set_int_max_str_digits(0)
calculator, seed, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
largest = int(sys.argv[4]) if len(sys.argv) > 4 else 701
R = random.Random(seed)
# digits: small ones; and where algorithms change (lib/digits.scm, lib/integers.scm)
SIZES = [1] * 6 + [2] * 6 + [3, 4, 5, 8, 13, 24, 29, 30, 31, 47, 48, 49, 50, 51, 79, 80, 81, 99, 101, 149, 151, 301, 650,
                             699, 700, 701, 999, 1001, 1400]
SPECIAL = [0, 1, 2, 3, 10, 2**30, 2**53 - 1, 2**53, 2**53 + 1, 2**59, 2**60 - 1, 2**60, 2**60 + 1, 2**61, 2**119,
           2**120 - 1, 2**120, 2**120 + 1, 2**180, 10**18, 10**36]

DIGITS = [0, 1, 2, 2**59 - 1, 2**59, 2**59 + 1, 2**60 - 2, 2**60 - 1, 2**60 - 1]

def natural(most):
    k = R.random()
    if k < .1: return R.choice(SPECIAL)
    size = R.choice([s for s in SIZES if s <= most])
    bits = R.randrange(60 * size - 59, 60 * size + 1)
    x = R.getrandbits(bits) | 1 << bits - 1
    if k < .2:                          # digits where carries, or the guess for a digit of a quotient, go to the limit
        return sum(R.choice(DIGITS + [R.getrandbits(60)]) << 60 * i for i in range(size))
    if k < .4:                          # long runs of ones and zeros
        for _ in range(R.randrange(1, 5)):
            i, j = sorted((R.randrange(bits), R.randrange(bits)))
            run = (1 << j - i) - 1 << i
            x = x | run if R.random() < .5 else x & ~run
    return x + R.choice([0, 0, 0, 1, -1]) if x else x
def integer(most): return natural(most) * R.choice([1, 1, -1])
def ratio(most): return Fraction(integer(most), natural(most) or 1)
def pair(f, most):
    a = f(most)
    return a, a + R.choice([0, 1, -1]) if R.random() < .1 else f(most)

def truncated(a, b):
    q = abs(a) // abs(b)
    if (a < 0) != (b < 0): q = -q
    return q, a - q * b
def text(x):
    if isinstance(x, float): return {math.inf: '+inf.0', -math.inf: '-inf.0'}.get(x, repr(x) if x == x else '+nan.0')
    return str(int(x)) if x == int(x) else f'{x.numerator}/{x.denominator}'
def in_radix(n, radix):
    s, m = '', abs(n)
    while m or not s: s, m = '0123456789abcdefghijklmnopqrstuvwxyz'[m % radix] + s, m // radix
    return ('-' if n < 0 else '') + s
def as_float(x):
    try: return x.numerator / x.denominator # correctly rounded
    except OverflowError: return math.inf if x > 0 else -math.inf

OPTIONAL = {'bits', 'shift', 'expt-mod'}     # R7RS has no such procedures; the answer may be "-"
questions, answers = [], []
def ask(op, arguments, *results):
    questions.append(' '.join([op] + [text(a) for a in arguments])); answers.append(results)

def ask_integers(a, b):
    l = [a + b, a - b, a * b, a * a, int(a < b), int(a == b)]
    if b: l += [*truncated(a, b), a // b, a % b, math.gcd(a, b), Fraction(a, b)]
    ask('integers', [a, b], *l)
    ask('bits', [a, b], a & b, a | b, a ^ b, ~a, (a if a >= 0 else ~a).bit_length(), (a if a >= 0 else ~a).bit_count())
def ask_division(b, q):                 # next to a multiple of b
    if b: ask_integers(q * b + R.choice([0, 0, 1, -1, b - 1, b + 1, -b, R.randrange(b)]) * R.choice([1, -1]), b * R.choice([1, 1, -1]))
def ask_nested(a, b):
    ask('nested', [a, b], a * a - b * b, a + b + a + 1, -a, a - b - 1 - b, a * b * a, int(a <= b), int(a >= b), int(a < b))

# A flonum x and an integer a that is mostly a fixnum. To compare them is exact: near 2^53, not every a is a flonum.
LARGE = [1 << 53, 1 << 60, (1 << 60) - 1, 1 << 52, 1 << 61, 1 << 80]
def ask_mixed():
    a = R.choice([0, 1, 2, 3, 7, R.randrange(100000), R.randrange(1 << 60), R.choice(LARGE) + R.randrange(-4, 5)]) * R.choice([1, -1])
    x = R.choice([0., 5e-324, 1e-9, .5, a + .5, a * 1., a * 1., math.nextafter(a, math.inf), math.nextafter(a, -math.inf),
                  R.random(), R.uniform(-1e6, 1e6), 1e300, math.inf, math.nan]) * R.choice([1, -1])
    b = float(a)
    over = lambda x, y: x / y if y else math.nan if x == 0 or x != x else math.copysign(math.inf, x) * math.copysign(1, y)
    order = [x < a, x == a, x > a, x <= a, x >= a]
    least, most = (x, x) if x != x else (b if a < x else x, b if a > x else x)
    ask('mixed', [x, a], *map(int, order + [a < x, a == x, a > x, a <= x, a >= x, x < 0, x == 0, x > 0]),
        x + b, b + x, x - b, b - x, x * b, b * x, over(x, b), over(b, x), least, most, abs(x))

for i in range(count):
    ask_mixed(); ask_mixed(); ask_mixed()
    most = largest if i % 10 == 0 else 51 if i % 3 == 0 else 5
    ask_integers(*pair(integer, most)); ask_division(natural(most), natural(most)); ask_division(natural(3), natural(3)); ask_nested(*pair(integer, most)); ask_nested(*pair(ratio, 5))
    a, s = integer(most), R.randrange(-300, 300)
    ask('shift', [a, s], a << s if s >= 0 else a >> -s)
    a = natural(most)
    if R.random() < .4: a = max(0, a * a + R.choice([0, 1, -1]))
    ask('sqrt', [a], math.isqrt(a), a - math.isqrt(a) ** 2)
    a, b = pair(ratio, 5)
    l = [a + b, a - b, a * b, int(a < b), int(a == b), math.floor(a), math.ceil(a), math.trunc(a), round(a), as_float(a),
         a.numerator, a.denominator]
    ask('ratios', [a, b], *(l + [a / b] if b else l))
    # Halfway between two flonums, or nearly; also subnormal and too large ones
    m, e = R.getrandbits(54) | 1 << R.randrange(54), R.choice([0, 1, 5, 80, R.randrange(-1140, 1000), -1074, -1075, -1076, 970, 971])
    a = m * Fraction(2) ** e * R.choice([1, -1]) + R.choice([0, 0, Fraction(1, 3 ** 700), -Fraction(1, 3 ** 700)])
    ask('ratios', [a, 0], a, a, 0, int(a < 0), int(a == 0), math.floor(a), math.ceil(a), math.trunc(a), round(a),
        as_float(a), a.numerator, a.denominator)
    x = math.ldexp(R.getrandbits(53) * R.choice([1, -1]), R.choice([0, 10, 50, -20, -53, R.randrange(-1100, 900)]))
    a = Fraction(x) + R.choice([0, 0, 1, -1, Fraction(1, 7), Fraction(-1, 10 ** 40)])
    ask('flonums', [x, a], Fraction(x), int(x < a), int(x == a), int(x > a), 1)
    if i % 4 == 0:
        a, n = ratio(3), R.randrange(-20, 40)
        if a or n >= 0: ask('expt', [a, n], a ** n)
        g = natural(largest if i % 40 == 0 else 24); a, b = pair(integer, 24)
        ask('gcd', [a * g, b * g], math.gcd(a * g, b * g))
        a, n, m = integer(24), natural(2), natural(151 if i % 100 == 0 else 24) or 1
        ask('expt-mod', [a, n, m], pow(a, n, m))
        a, radix = integer(largest if i % 40 == 0 else 51), R.choice([2, 3, 4, 7, 8, 10, 10, 10, 16, 32, 36, R.randrange(2, 37)])
        ask('radix', [a, radix], in_radix(a, radix), 1)

if largest >= 5000:                     # division by an inverse, and transforms of many sizes
    for n, m in [(4000, 3999), (8001, 4000), (8001, 4001), (9000, 4005), (12000, 1000), (20000, 4001), (17000, 12000), (30000, 300)]:
        ask_integers(R.getrandbits(60 * n), -R.getrandbits(60 * m) | 1)

run = subprocess.run([calculator], input='\n'.join(questions) + '\n', capture_output=True, text=True)
lines = run.stdout.split('\n')[:-1]
wrong = compared = skipped = 0
def same(got, wanted):
    if isinstance(wanted, float):
        x = float(got.replace('inf.0', 'inf').replace('nan.0', 'nan'))
        return x != x if wanted != wanted else x == wanted and math.copysign(1, x) == math.copysign(1, wanted)
    return got == (wanted if isinstance(wanted, str) else text(wanted))
for question, line, answer in zip(questions, lines, answers):
    got = line.split(' ')
    if got == ['-'] and 'r7rs' in calculator and question.split(' ')[0] in OPTIONAL: skipped += 1; continue
    compared += len(answer)
    if len(got) != len(answer) or not all(map(same, got, answer)):
        wrong += 1
        if wrong < 5: print('WRONG', question[:200], '\n    got     ', line[:300], '\n    expected', ' '.join(map(text, answer))[:300])
if run.returncode or len(lines) != len(questions):
    print(f'the calculator stopped after {len(lines)} of {len(questions)} questions:', run.stderr[:500]); wrong += 1
print(f'numbers: {len(questions) - skipped} questions, {compared} results compared with Python, {wrong} wrong')
sys.exit(wrong > 0)
