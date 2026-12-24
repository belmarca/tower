#!/usr/bin/env python3
"""Differential fuzzer for evaluation: random programs, run by the seed and by Gambit.

    fuzz-eval.py [--build DIR] [--first N] [--count N] [--jobs N] [--keep DIR]

Each program depends only on its number. Programs terminate by construction:
recursion and loops count down. They are mostly well typed, with mistakes on
purpose: %trap logs the failed operation and returns a number, so error
handling and its order are compared too. The seed also runs with a small heap
between collections, which must not change the output.

Generated programs avoid the few places where the Gambit shim is known to
differ from the specification: see tests/seed/golden/seed-only.scm.
"""
import argparse, os, random, resource, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

PRELUDE = f'''(include "{ROOT}/tests/seed/show.scm")
(define (list . l) l)
(define traps 0)
(define (%trap op a b)
  (set! traps (+ traps 1))
  (if (> traps 300) (begin (show 'enough) (%exit 0)))
  (show 'trap op a b)
  traps)
(define-macro (when c . body) (list 'if c (cons 'begin body) #f))
(define-macro (swap! a b) (let ((t (make-symbol "t"))) (list 'let (list (list t a)) (list 'set! a b) (list 'set! b t))))
(define-macro (my-and . l) (if (null? l) #t (if (null? (cdr l)) (car l) (list 'if (car l) (cons 'my-and (cdr l)) #f))))
(define-macro (def-pair a b v) (list 'begin (list 'define a v) (list 'define b (list 'cons a a))))
(define-macro (repeat n . body)
  (let ((loop (make-symbol "loop")) (i (make-symbol "i")))
    (list 'let loop (list (list i n)) (cons 'if (list (list '> i 0) (cons 'begin (append2 body (list (list loop (list '- i 1))))) ''done)))))
'''.replace("(define-macro (when", '''(define (append2 a b) (if (null? a) b (cons (car a) (append2 (cdr a) b))))
(define-macro (when''')

NAMES = ['a', 'b', 'c', 'd', 'x', 'y', 'z', 'x', 'y', 'if', 'quote', 'when', 'car', '+', 'list', 'vector', 'let', 'begin']

INTS = ['0', '1', '-1', '2', '3', '5', '7', '10', '-8', '100', '255', '61', '1152921504606846975',
        '-1152921504606846976', '1073741824', '4294967296']
FLOATS = ['0.', '1.', '-1.5', '.5', '1e10', '3.25', '-2e-3', '1e300', '1e-300', '1e200', '-0.0', '+inf.0', '-inf.0']
ATOMS = ["'()", '#t', '#f', "'sym", "'other", '#\\a', '#\\space', '"str"', '"a longer string"', "'(1 2 3)", "'(a . b)", "'#(1 x)"]

ARITH = ['+', '-', '*', '/', '+', '-', 'quotient', 'remainder', 'bitwise-and', 'bitwise-or', 'bitwise-xor',
         'wrap+', 'wrap-', 'wrap*', 'shift-left', 'shift-right']
COMPARE = ['<', '>', '<=', '>=', '=']
TESTS = ['pair?', 'null?', 'fixnum?', 'flonum?', 'char?', 'symbol?', 'string?', 'vector?', 'procedure?']


class Generator:
    def __init__(self, number):
        self.r = random.Random(number)
        self.globals = {}                       # name -> type
        self.functions = {}                     # name -> arity; take a fuel argument first
        self.unique = 0

    def name(self, prefix='v'):
        self.unique += 1
        return f'{prefix}{self.unique}'

    # An environment maps local names to a type: int, any, vec, str, counter (an int that is
    # never assigned, or we might loop forever), or a tuple ('fun', arity). A name in `env`
    # hides the core form, macro or primitive.
    def usable(self, env, *names): return not any(n in env for n in names)

    def variables(self, env, *types):
        found = [n for n, t in env.items() if t in types]
        return found + [n for n, t in self.globals.items() if t in types and n not in env]

    def constant(self):
        k = self.r.random()
        return self.r.choice(INTS if k < .6 else FLOATS if k < .75 else ATOMS)

    def constant_in(self, env):
        c = self.constant()
        return '5' if c.startswith("'") and 'quote' in env else c

    def int(self, d, env):
        r = self.r
        if r.random() < .04: return self.any(d, env)            # a type error, perhaps
        if d <= 0 or r.random() < .2:
            v = self.variables(env, 'int', 'counter')
            return r.choice(v) if v and r.random() < .7 else r.choice(INTS)
        k = r.random()
        if k < .5:
            op = r.choice(ARITH)
            if not self.usable(env, op): return r.choice(INTS)
            n = 2
            if op in ('+', '*', '-', 'bitwise-or', 'bitwise-xor') and r.random() < .2: n = 3
            if op.startswith('shift'): return f'({op} {self.int(d-1, env)} {r.choice(["0", "1", "3", "60", "61", "30"])})'
            # The shim computes the third operand before the first operation: only constants there.
            return f'({op} {self.int(d-1, env)} {self.int(d-1, env)}{" " + r.choice(INTS) if n == 3 else ""})'
        if k < .6 and self.usable(env, 'car'):
            return f'(vector-length {self.vec(d-1, env)})' if r.random() < .5 else f'(string-length {self.str(d-1, env)})'
        if k < .68: return f'(byte-ref {self.str(d-1, env)} {r.choice("0123")})'
        return self.common(d, env, self.int)

    def vec(self, d, env):
        r = self.r
        v = self.variables(env, 'vec')
        if v and r.random() < .7: return r.choice(v)
        if d > 0 and self.usable(env, 'vector'):
            return f'(vector {" ".join(self.any(d-1, env) for _ in range(r.randrange(4)))})'
        return f'(make-vector {r.randrange(4)} {r.choice(INTS)})'

    def str(self, d, env):
        v = self.variables(env, 'str')
        if v and self.r.random() < .7: return self.r.choice(v)
        return self.r.choice(['"abc"', '""', '(make-string 3 65)', '(symbol-name (string->symbol "q"))'])

    def test(self, d, env):
        r = self.r
        if d <= 0: return r.choice(['#t', '#f'])
        op = r.choice(COMPARE + TESTS + ['eq?'])
        if op in COMPARE:
            if r.random() < .1: return f'({op} {self.int(d-1, env)} {r.choice(INTS)} {r.choice(INTS)})'
            return f'({op} {self.int(d-1, env)} {self.int(d-1, env)})'
        if op == 'eq?':                         # not on flonums or strings: identity is not specified
            return f"(eq? {self.int(0, env)} {r.choice(INTS)})"
        return f'({op} {self.any(d-1, env)})'

    def any(self, d, env):
        r = self.r
        if d <= 0:
            v = [n for n, t in env.items() if t in ('int', 'counter', 'any', 'vec', 'str') or t[0] == 'fun']
            return r.choice(v) if v and r.random() < .6 else self.constant_in(env)
        k = r.random()
        if k < .25: return self.int(d, env)
        if k < .33: return self.vec(d, env)
        if k < .37: return self.str(d, env)
        if k < .45: return self.test(d, env)
        if k < .55: return f'(cons {self.any(d-1, env)} {self.any(d-1, env)})'
        if k < .60 and self.usable(env, 'car'):
            return f'({r.choice(["car", "cdr"])} {self.any(d-1, env)})'
        if k < .64: return f'(vector-ref {self.vec(d-1, env)} {r.choice("012")})'
        if k < .68: return f'(vector-set! {self.vec(d-1, env)} {r.choice("012")} {self.int(d-1, env)})'
        if k < .72 and self.usable(env, 'lambda'): return self.function(d, env, r.randrange(3))
        if k < .74: return self.constant_in(env)
        return self.common(d, env, self.any)

    # Forms that make sense for every type; `kind` generates the value.
    def common(self, d, env, kind):
        r = self.r
        k = r.randrange(16)
        sub = d - 1
        if k <= 1 and self.usable(env, 'if'):
            return f'(if {self.test(sub, env)} {kind(sub, env)} {kind(sub, env)})'
        if k <= 4 and self.usable(env, 'let'):
            names = r.sample(sorted(set(NAMES)), r.randrange(4))
            new, bindings = dict(env), []
            for n in names:
                t, e = self.typed(sub, env)
                new[n] = t
                bindings.append(f'({n} {e})')
            return f'(let ({" ".join(bindings)}) {self.body(sub, new, kind)})'
        if k == 5 and self.usable(env, 'begin'):
            return f'(begin {self.effect(sub, env)} {kind(sub, env)})'
        if k == 6 and self.usable(env, 'letrec', 'if', 'lambda', '+'):
            f, g, n = self.name('f'), self.name('g'), self.name('n')
            new = dict(env); new[n] = 'counter'
            call = lambda h: f'(if (> {n} 0) ({h} (- {n} 1)) {kind(sub, new)})'
            return f'(letrec (({f} (lambda ({n}) {call(g)})) ({g} (lambda ({n}) {call(f)}))) ({f} {r.randrange(5)}))'
        if k <= 8 and self.usable(env, 'let', 'if', 'lambda'):      # a loop that counts down
            loop, i = self.name('loop'), self.name('i')
            acc = r.choice(['acc', 'x', 'y'])
            new = dict(env); new[i] = 'counter'; new[acc] = 'any'
            step = f'({loop} (- {i} 1) {self.any(sub, new)})'
            if r.random() < .3: step = f'(cons {i} {step})'
            if r.random() < .3 and self.usable(new, 'begin'): step = f'(begin {self.effect(sub, new)} {step})'
            return f'(let {loop} (({i} {r.randrange(6)}) ({acc} {self.any(sub, env)})) (if (> {i} 0) {step} {kind(sub, new)}))'
        if k <= 10:
            v = [(n, t[1]) for n, t in env.items() if t[0] == 'fun']
            if v:
                f, arity = r.choice(v)
                if r.random() < .03: arity += r.choice([-1, 1])
                return f'({f} {" ".join(self.any(sub, env) for _ in range(arity))})'
        if k == 11 and self.functions:
            f = r.choice(list(self.functions))
            if self.usable(env, f):
                args = [self.any(sub, env) for _ in range(self.functions[f])]
                if r.random() < .3 and self.usable(env, 'list'):
                    return f'(apply {f} (list {r.randrange(3)} {" ".join(args)}))'
                return f'({f} {r.randrange(3)} {" ".join(args)})'
        if k == 12 and self.usable(env, 'lambda'):
            kk = self.name('k')
            new = dict(env); new[kk] = ('fun', 1)
            return f'(call/cc (lambda ({kk}) {self.body(sub, new, kind)}))'
        if k == 13 and self.usable(env, 'lambda'):
            n = r.randrange(3)
            return f'({self.function(sub, env, n)} {" ".join(self.any(sub, env) for _ in range(n))})'
        if k == 14 and self.usable(env, 'let', 'if', 'lambda', 'set!', 'begin', '+'):
            # Enter a continuation again, a bounded number of times.
            c, n, v = self.name('c'), self.name('n'), self.name('v')
            new = dict(env); new[n] = new[v] = 'counter'
            return (f'(let (({c} #f) ({n} 0)) (let (({v} (call/cc (lambda (k) (set! {c} k) 0)))) '
                    f'(set! {n} (+ {n} 1)) {self.effect(sub, new)} (if (< {n} {r.randrange(1, 4)}) ({c} {n}) {kind(sub, new)})))')
        if k == 15 and self.usable(env, 'my-and', 'if'):
            return f'(my-and {self.test(sub, env)} {self.test(sub, env)} {kind(sub, env)})'
        return kind(sub, env)

    def typed(self, d, env):
        k = self.r.random()
        if k < .4: return 'int', self.int(d, env)
        if k < .5: return 'vec', self.vec(d, env)
        if k < .6: return 'str', '(make-string 3 66)'
        if k < .8 and self.usable(env, 'lambda'):
            n = self.r.randrange(3)
            return ('fun', n), self.function(d, env, n)
        return 'any', self.any(d, env)

    def function(self, d, env, arity):
        names = self.r.sample(['a', 'b', 'c', 'x', 'y', 'z', 'car', 'if'], arity)
        new = dict(env)
        for n in names: new[n] = 'any'
        if self.r.random() < .15:
            rest = self.r.choice(['rest', 'more'])
            new[rest] = 'any'
            params = f'({" ".join(names)} . {rest})' if names else rest
        else: params = f'({" ".join(names)})'
        return f'(lambda {params} {self.body(d-1, new, self.any)})'

    # Definitions, then effects, then a value.
    def body(self, d, env, kind):
        r, parts = self.r, []
        if r.random() < .2 and self.usable(env, 'define', 'begin'):
            new = dict(env)
            for _ in range(r.randrange(1, 4)):
                n = self.name('i')
                if r.random() < .5:
                    t, e = self.typed(d, new)
                    parts.append(f'(define {n} {e})')
                else:
                    t = ('fun', 1)
                    inner = dict(new); inner['p'] = 'any'
                    parts.append(f'(define ({n} p) {self.body(d-1, inner, self.any)})')
                new[n] = t
                if r.random() < .15 and self.usable(new, 'def-pair', 'cons'):
                    a, b = self.name('m'), self.name('m')
                    parts.append(f'(def-pair {a} {b} {self.int(d-1, new)})')
                    new[a], new[b] = 'any', 'any'
            env = new
        while r.random() < .3: parts.append(self.effect(d-1, env))
        parts.append(kind(d, env))
        return ' '.join(parts)

    def effect(self, d, env):
        r = self.r
        v = [n for n, t in env.items() if t in ('int', 'any')]
        k = r.random()
        if v and k < .5 and self.usable(env, 'set!'): return f'(set! {r.choice(v)} {self.int(d, env)})'
        if len(v) > 1 and k < .6 and self.usable(env, 'swap!', 'let', 'set!'):
            a, b = r.sample(v, 2)
            if env[a] == env[b]: return f'(swap! {a} {b})'
        if k < .7 and self.usable(env, 'when', 'if', 'begin'): return f'(when {self.test(d-1, env)} {self.effect(d-1, env)})'
        if k < .8 and self.usable(env, 'repeat', 'let', 'if', 'begin', 'quote'):
            return f'(repeat {r.randrange(4)} {self.effect(d-1, env)})'
        g = self.variables(env, 'gint')
        if g and self.usable(env, 'set!'): return f'(set! {r.choice(g)} {self.int(d, env)})'
        return f'(show {self.any(max(d, 0), env)})'

    def program(self):
        r, out = self.r, [PRELUDE]
        for _ in range(r.randrange(1, 4)):
            n = self.name('g')
            out.append(f'(define {n} {self.int(1, {})})')
            self.globals[n] = 'gint'
        for _ in range(r.randrange(2, 6)):
            n, arity = self.name('fun'), r.randrange(3)
            env = {p: 'any' for p in r.sample(['a', 'b', 'x', 'y', 'list'], arity)}
            params = ' '.join(['fuel'] + list(env))
            self.functions[n] = arity
            # Calls to global functions have a small fuel; each uses some, by not calling at 0.
            saved, self.functions = self.functions, {}
            inner = self.body(3, env, self.any)
            self.functions = saved
            again = f"({n} (- fuel 1) {' '.join(self.any(1, env) for _ in range(arity))})"
            again = r.choice([again, f'(cons fuel {again})', f'(begin {self.effect(2, env)} {again})'])
            out.append(f'(define ({n} {params}) (if (<= fuel 0) (let () {inner}) {again}))')
        for _ in range(r.randrange(4, 14)):
            k = r.random()
            if k < .15: out.append(self.effect(3, {}))
            else: out.append(f'(show {self.any(r.randrange(1, 6), {})})')
        out.append(f'(show {" ".join(self.globals)})')
        return '\n'.join(out) + '\n'


# Some programs build huge values. Never let that hurt the machine.
def limit(): resource.setrlimit(resource.RLIMIT_AS, (1 << 30, 1 << 30))

def execute(command, env={}, limited=True):
    try:
        p = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10,
                           env={**os.environ, 'ASAN_OPTIONS': 'hard_rss_limit_mb=1000', **env},
                           preexec_fn=limit if limited else None)
        return p.stdout, p.returncode, p.stderr
    except subprocess.TimeoutExpired:
        return b'', 'timeout', b''


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--build', default=f'{ROOT}/build/seed-tests', help='where run.sh made seed and seed-asan')
    a.add_argument('--first', type=int, default=1)
    a.add_argument('--count', type=int, default=200)
    a.add_argument('--jobs', type=int, default=4)
    a.add_argument('--keep', default=f'{ROOT}/build/fuzz-eval', help='where failing programs go')
    o = a.parse_args()
    os.makedirs(o.keep, exist_ok=True)

    def one(number):
        path = f'{o.keep}/{number}.scm'
        with open(path, 'w') as f: f.write(Generator(number).program())
        gambit = execute(['gsi', f'{ROOT}/tests/gambit/run.scm', path])
        if gambit[1] != 0 and (gambit[1] == 'timeout' or b' overflow' in gambit[2] or gambit[1] < 0):
            os.remove(path)
            return 'skipped (too big)'
        seed = execute([o.build + '/seed', path])
        stressed = execute([o.build + '/seed-asan', path], {'SEED_GC_STRESS': str(number % 50)}, limited=False)
        if seed == stressed and seed[:2] == gambit[:2] and seed[1] == 0:
            os.remove(path)
            return 'with traps' if b'trap' in seed[0] else 'without traps'
        for name, (stdout, status, stderr) in (('seed', seed), ('stressed', stressed), ('gambit', gambit)):
            with open(f'{o.keep}/{number}.{name}', 'wb') as f:
                f.write(stdout + stderr + f'\n[exit {status}]\n'.encode())
        print(f'FAIL: {path}', flush=True)
        return 'failed'

    with ThreadPoolExecutor(o.jobs) as pool:
        results = list(pool.map(one, range(o.first, o.first + o.count)))
    print(f'fuzz-eval: {o.count} programs: ' + ', '.join(f'{results.count(k)} {k}' for k in sorted(set(results))))
    sys.exit('failed' in results)


main()
