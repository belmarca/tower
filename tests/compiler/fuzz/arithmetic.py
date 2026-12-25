"""Random programs that compute with exact numbers and flonums: for src/arithmetic.scm, lib/exact.scm and what
src/improve.scm finds out about ranges. `r7rs.py` has numbers too, but of known types; here nothing is known, and a
type error may be in the middle of an expression.

Each procedure is a nested expression, or a loop, of its parameters and of constants, and is applied to many
combinations of numbers: small ones, some near the limits of fixnums (61 bits), larger ones, ratios, flonums with
their special values; rarely to something that is no number.

What R7RS leaves open where exact numbers and flonums meet, Gambit does in another way: (* 0 1.5) is 0, (/ 1. 0) an
error. Zeros are everywhere here, so these cases are not avoided; Gambit gets our rule: `as_ours`.
"""
import random

OURS = '''(import (except (scheme base) truncate-quotient truncate-remainder + - * / quotient remainder modulo floor round truncate)
        (rename (only (scheme base) + - * / quotient remainder modulo floor round truncate) (floor g-floor) (round g-round) (truncate g-truncate) (+ g+) (- g-) (* g*) (/ g/) (quotient g-quotient) (remainder g-remainder) (modulo g-modulo)))
(import (scheme inexact) (rename (only (gambit) bitwise-and bitwise-ior bitwise-xor) (bitwise-ior bitwise-or)))
;; If one of them is a flonum, the operation is that on flonums.
(define (mixed op)
  (lambda (a b)
    (if (and (number? a) (number? b) (not (eq? (exact? a) (exact? b)))) (op (inexact a) (inexact b)) (op a b))))
(define (from-the-left op)
  (let ((op2 (mixed op)))
    (lambda l
      (if (or (null? l) (null? (cdr l))) (apply op l)
          (let loop ((x (car l)) (l (cdr l))) (if (null? l) x (loop (op2 x (car l)) (cdr l))))))))
(define + (from-the-left g+)) (define - (from-the-left g-)) (define * (from-the-left g*)) (define / (from-the-left g/))
;; Division of whole numbers is exact, and then rounded.
(define (whole op)
  (lambda (a b)
    (if (and (integer? a) (integer? b) (not (and (exact? a) (exact? b)))) (inexact (op (exact a) (exact b))) (op a b))))
(define quotient (whole g-quotient)) (define remainder (whole g-remainder)) (define modulo (whole g-modulo))
(define truncate-quotient quotient) (define truncate-remainder remainder)
;; An infinity is a whole number.
(define (to-whole op) (lambda (x) (if (and (number? x) (inexact? x) (or (infinite? x) (nan? x))) x (op x))))
(define floor (to-whole g-floor)) (define round (to-whole g-round)) (define truncate (to-whole g-truncate))
'''


def as_ours(program):
    """The program for Gambit, with our rule."""
    return OURS + program.replace('(import (scheme base) ', '(import ', 1)

FIXNUM = 1 << 60                                # the first that is not one
SMALL = ['0', '1', '-1', '2', '3', '-3', '7', '10', '-10', '100', '255']
LIMITS = [str(s * FIXNUM + d) for s in (1, -1) for d in (-2, -1, 0, 1)] + [str(s * (FIXNUM // 2) + d) for s in (1, -1) for d in (-1, 0, 1)] + \
    [str(1 << 30), str((1 << 30) + 1), str(-(1 << 30)), str(1 << 53), str((1 << 53) + 1), str(1 << 59), '1073741789', '-1073741789']
BIG = [str(1 << 61), str(1 << 62), str(-(1 << 62)), str((1 << 64) - 1), str(1 << 64), str(-(1 << 64)), str(10 ** 30), str(-(10 ** 30) - 7), str((1 << 128) + 1)]
RATIOS = ['1/2', '-1/2', '1/3', '2/3', '-7/3', '22/7', f'{FIXNUM - 1}/2', f'1/{FIXNUM - 1}', f'{FIXNUM + 1}/{FIXNUM}', f'-1/{1 << 64}']
FLONUMS = ['0.5', '-0.5', '1.0', '-1.0', '2.0', '3.0', '1.5', '-2.5', '1e10', '1e18', '-1e18', '1152921504606846976.0', '9007199254740992.0', '1e300', '-1e300', '1e-300', '0.1', '1e19']
SPECIAL = ['0.0', '-0.0', '+inf.0', '-inf.0', '+nan.0']
OTHERS = ["'a", '#f', '"s"', "'()", '#\\a', "'(1)", 'car']


class ArithmeticGenerator:
    def __init__(self, number, core=False):
        self.rng = random.Random(f'arithmetic {number}')
        self.core = core
        self.count = 0

    def pick(self, l):
        return self.rng.choice(l)

    def chance(self, p):
        return self.rng.random() < p

    def constant(self, other=.02):
        if self.chance(other):
            return self.pick(OTHERS)
        return self.pick(self.pick([SMALL, SMALL, SMALL, SMALL, LIMITS, LIMITS, LIMITS, BIG, RATIOS, FLONUMS, FLONUMS, FLONUMS + SPECIAL]))

    def atom(self):
        return self.pick(self.vars) if self.chance(.72) else self.constant()

    def expr(self, depth):
        if depth <= 0:
            return self.atom()
        e = lambda: self.expr(depth - self.pick([1, 1, 2]))
        kind = self.rng.random()
        if kind < .5:
            op = self.pick('++++----***/')
            n = self.pick([2, 2, 2, 2, 2, 3, 3, 4, 1, 5]) if op != '/' else self.pick([2, 2, 2, 3])
            return [op] + [e() for _ in range(n)]
        if kind < .66:
            return self.division(e())
        if kind < .72:
            return [self.pick(['abs', 'max', 'min', 'abs' if self.core else 'square', 'exact->inexact' if self.core else 'inexact', 'floor', 'round', 'truncate']), e()]
        if kind < .77 and self.core:
            return [self.pick(['bitwise-and', 'bitwise-or', 'bitwise-xor']), e(), e()]
        if kind < .88:
            return ['if', self.test(depth), e(), e()]
        self.count += 1
        x = f'x{self.count}'
        value, saved = e(), self.vars
        self.vars = self.vars + [x, x]
        form = ['let', [[x, value]], e()]
        self.vars = saved
        return form

    def division(self, a):
        op = self.pick(['quotient', 'quotient', 'remainder', 'remainder', 'modulo'] + ([] if self.core else ['truncate-quotient', 'truncate-remainder']))
        return [op, a, self.pick(['1', '2', '3', '7', '10', '-1', '-2', '-3', '0', '1000000007', str(FIXNUM - 1), str(-FIXNUM), str(1 << 64), self.pick(self.vars), self.pick(self.vars), self.pick(self.vars), self.atom()])]

    def test(self, depth):
        e = lambda: self.expr(depth - 2)
        op = self.pick(['<', '<', '>', '<=', '>=', '=', '='])
        return self.pick([
            lambda: [op, e(), e()], lambda: [op, e(), e()], lambda: [op, self.pick(self.vars), self.constant(0)], lambda: [op, self.constant(0), self.pick(self.vars)],
            lambda: [op, e(), e(), e()], lambda: ['and', ['exact-integer?', self.pick(self.vars)], [op, self.pick(self.vars), self.constant(0)]],
            lambda: [self.pick(['zero?', 'positive?', 'negative?', 'exact-integer?', 'integer?', 'even?', 'odd?']), self.pick(self.vars)],
            lambda: ['not', [op, self.pick(self.vars), e()]]])()

    def loop(self):
        """Counters whose range is known, and sums that leave that of fixnums, or not."""
        self.count += 1
        i, acc, saved = f'i{self.count}', f's{self.count}', self.vars
        step = self.pick(['1', '1', '2', '3', '-1', self.pick(['1/2', '0.5', '1073741789'])])
        start = self.pick(['0', '0', '1', '10', '-5', str(FIXNUM - 4), str(-FIXNUM + 3), str(FIXNUM), '0.0', self.pick(saved)])
        first = self.pick(['0', '1', '0.0', str(FIXNUM - 20), self.pick(saved), '1/3'])
        self.vars = saved + [i, i, acc, acc]
        new = ['bounded', self.expr(self.pick([1, 2, 2]))]
        done = self.pick([['>=', i, self.pick(saved)], ['=', i, self.pick(['3', '10', self.pick(saved)])], ['<', self.pick(['20', '1000']), i]])
        self.vars = saved
        turns = f'n{self.count}'                # it ends in any case
        return ['let', 'loop', [[i, start], [acc, first], [turns, '0']],
                ['if', ['or', ['=', turns, self.pick(['5', '12', '40'])], done], ['list', i, acc], ['loop', self.pick([['+', i, step], ['+', i, step], ['-', i, step]]), new, ['+', turns, '1']]]]

    def case(self):
        forms, results = [], []
        for n in range(self.pick([1, 2, 2, 3])):
            params = ['a', 'b', 'c'][:self.pick([1, 2, 2, 3])]
            self.vars = params
            body = self.loop() if self.chance(.25) else self.expr(self.pick([2, 3, 3, 4]))
            forms.append(['define', [f'f{n}@'] + params, body])
            arguments = [['list'] + [self.constant(.03) for _ in params] for _ in range(self.pick([8, 12, 16]))]
            if self.chance(.2):                 # called directly: may be inlined, with constants
                results += [['attempt', ['lambda', [], [f'f{n}@'] + a[1:]]] for a in arguments[:4]]
            else:
                results.append(['try-all', f'f{n}@', ['list'] + arguments])
        return forms + [['define', ['test@'], ['list'] + results]]
