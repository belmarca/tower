"""Random programs that stress what a compiler gets wrong.

    case = Generator(number).case()

A case is a list of top-level definitions, the last being (define (test@) ...).
Forms are Python lists of forms and strings. In global names, "@" stands for the
number of the case, so that many cases fit in one program: see `text`.

Programs are typed when generated, except on purpose: a type says what an
expression most probably returns. Types:

    int flo num bool sym chr str vec lst rec any     data; vec and lst hold anything
    ('fun', (type ...), rest?, type)                 procedures
    count                                            the argument that makes recursion end
    small-count                                      the same, of a procedure that calls itself once

Recursion ends by construction, since a procedure that can call itself gets a
smaller count each time; what escapes this (procedures stored in data) is caught
by (tick). Where the language leaves something open we stay away: eq? on
flonums, changing literals, reading a letrec variable before its value.
"""
import random

from everyday import Everyday

DATA = ['int', 'int', 'int', 'flo', 'num', 'bool', 'sym', 'chr', 'str', 'vec', 'lst', 'lst', 'rec', 'any']
INTS = ['0', '1', '2', '3', '5', '7', '-1', '-3', '10', '100', '255', '-4096']
BIG_INTS = ['1152921504606846975', '-1152921504606846976', '1152921504606846974', '536870912', '-536870913', '4294967296']
FLONUMS = ['0.', '1.', '.5', '-1.5', '2.25', '3.', '100.', '-7.']
ODD_FLONUMS = ['-0.', '1e300', '1e100', '1e-100', '3e-150', '1e-300', '-1e200', '4.9e-324', '1.7976931348623157e308', '+inf.0', '-inf.0', '+nan.0',
               '1152921504606846976.', '-1152921504606846976.', '9007199254740993.']
SYMBOLS = ['a', 'b', 'foo', 'bar', 'x']
CHARS = ['#\\a', '#\\Z', '#\\space', '#\\0', '#\\x3bb']
STRINGS = ['""', '"a"', '"abc"', '"hello world"', '"b"']
NAMES = ['a', 'b', 'c', 'd', 'e', 'x', 'y', 'z', 'u', 'v', 'w', 'p', 'q', 'r', 's', 't', 'i', 'j', 'k', 'l', 'm', 'n']


def text(form, number):
    """The source text of a form of the case with the given number."""
    if isinstance(form, str):
        return form.replace('@', f'.{number}') if form[0] != '"' and form[0] != '#' else form
    return '(' + ' '.join(text(f, number) for f in form) + ')'


def size(form):
    return 1 if isinstance(form, str) else 1 + sum(map(size, form))


def is_fun(type):
    return isinstance(type, tuple)


class Generator(Everyday):
    def __init__(self, number):
        self.rng = random.Random(number)
        self.counter = 0
        self.globals = {}                       # name -> type
        self.assignable = set()                 # variables, local or global, that set! may change
        self.with_ks, self.makers = [], []      # global procedures, see everyday.py

    # ---- Choices

    def chance(self, p):
        return self.rng.random() < p

    def pick(self, l):
        return self.rng.choice(l)

    def weighted(self, *choices):
        """Call one of the (weight, function) pairs."""
        choices = [c for c in choices if c]
        n = self.rng.uniform(0, sum(w for w, _ in choices))
        for w, f in choices:
            n -= w
            if n <= 0:
                return f()
        return choices[-1][1]()

    def fresh(self, base=None):
        """A local name. Usually an ordinary one, that may hide another variable."""
        if base is None and self.chance(.6):
            return self.pick(NAMES)
        self.counter += 1
        return f'{base or self.pick(NAMES)}{self.counter}'

    def variables(self, env, *types):
        everything = {**self.globals, **env}
        return [v for v, t in everything.items() if t in types]

    def functions(self, env, result=None):
        everything = {**self.globals, **env}
        return [(v, t) for v, t in everything.items() if is_fun(t) and (result is None or t[3] == result)]

    def mark(self, env, name, type, assignable=None):
        """env with one more variable."""
        new = dict(env)
        new[name] = type
        self.assignable.discard(name)
        if type != 'count' and (self.chance(.35) if assignable is None else assignable):
            self.assignable.add(name)
        return new

    def fun_type(self, depth=1):
        params = tuple(self.pick(DATA) if depth == 0 or self.chance(.85) else self.fun_type(0)
                       for _ in range(self.pick([0, 1, 1, 1, 2, 2, 3, 4, 5, 7])))
        return ('fun', params, self.chance(.15), self.pick(DATA))

    # ---- Expressions

    def expr(self, type, env, size):
        """An expression that (most probably) returns a value of the type. size: about how many forms."""
        if type == 'count':
            counts = self.variables(env, 'count')
            return ['-', self.latest(env, counts), '1'] if counts else self.pick(['0', '1', '2', '3', '5'])
        if type == 'small-count':
            return self.pick(['0', '1', '3', '6'])
        if self.chance(.004):                   # a mistake
            type = self.pick(DATA)
        if is_fun(type):
            return self.procedure(type, env, size)
        if size <= 1 or self.chance(.03):
            return self.simple(type, env)
        if self.chance(.5):
            return self.common(type, env, size)
        return getattr(self, 'make_' + type)(env, size)

    def latest(self, env, names):
        """The innermost of the variables that count down: calls must use this one."""
        return [n for n in env if n in names][-1]

    def split(self, size, n):
        """Sizes for n subexpressions."""
        size = max(size - 1, n)
        cuts = sorted(self.rng.randint(0, size) for _ in range(n - 1)) if n > 1 else []
        return [b - a for a, b in zip([0] + cuts, cuts + [size])]

    def exprs(self, types, env, size):
        return [self.expr(t, env, s) for t, s in zip(types, self.split(size, len(types)))] if types else []

    def simple(self, type, env):
        variables = self.variables(env, type)
        if variables and self.chance(.75):
            return self.pick(variables)
        if type == 'num':
            type = self.pick(['int', 'flo'])
        if type == 'any':
            everything = self.variables(env, 'int', 'flo', 'num', 'bool', 'sym', 'chr', 'str', 'vec', 'lst', 'rec')
            if everything and self.chance(.6):
                return self.pick(everything)
            type = self.pick(DATA[:-1])
            if type == 'num':
                type = 'flo'
        return {
            'int': lambda: self.pick(BIG_INTS if self.chance(.04) else INTS),
            'flo': lambda: self.pick(ODD_FLONUMS if self.chance(.15) else FLONUMS),
            'bool': lambda: self.pick(['#t', '#f']),
            'sym': lambda: ['quote', self.pick(SYMBOLS)],
            'chr': lambda: self.pick(CHARS),
            'str': lambda: ['string-copy', self.pick(STRINGS)],
            'vec': lambda: ['vector'] + [self.pick(INTS) for _ in range(self.rng.randint(0, 3))],
            'lst': lambda: self.pick([['quote', []], ['list', '1', '2'], ['list', self.pick(INTS)], ['list', '1', '.5', "'a"]]),
            'rec': lambda: ['make-point', '1', '2.5', "'()"],
        }[type]()

    def common(self, type, env, size):
        """Forms that can return anything."""
        T = type
        calls = self.functions(env, T)

        def if_():
            a, b, c = self.split(size, 3)
            return ['if', self.test(env, a), self.expr(T, env, b), self.expr(T, env, c)]

        def cond():
            n = self.rng.randint(1, 3)
            sizes = self.split(size, 2 * n + 1)
            clauses = []
            for i in range(n):
                if self.chance(.12):            # (cond (test => receiver))
                    clauses.append([self.expr('int', env, sizes[2 * i]), '=>',
                                    self.procedure(('fun', ('any',), False, T), env, sizes[2 * i + 1])])
                else:
                    clauses.append([self.test(env, sizes[2 * i])] + self.body(T, env, sizes[2 * i + 1]))
            return ['cond'] + clauses + [['else', self.expr(T, env, sizes[-1])]]

        def let():
            n = self.rng.randint(1, 3)
            types = [self.binding_type() for _ in range(n)]
            sizes = self.split(size, n + 1)
            values = [self.expr(t, env, s) for t, s in zip(types, sizes)]
            names = [self.fresh() for _ in range(n)]
            if len(set(names)) < n:
                names = [self.fresh('v') for _ in range(n)]
            inner = env
            for name, t in zip(names, types):
                inner = self.mark(inner, name, t)
            return ['let', [list(b) for b in zip(names, values)]] + self.body(T, inner, sizes[-1])

        def let_star():
            n = self.rng.randint(1, 4)
            sizes = self.split(size, n + 1)
            bindings, inner = [], env
            for i in range(n):
                t, name = self.binding_type(), self.fresh()
                bindings.append([name, self.expr(t, inner, sizes[i])])
                inner = self.mark(inner, name, t)
            return ['let*', bindings] + self.body(T, inner, sizes[-1])

        def begin():
            return ['begin'] + self.effects(env, size // 2) + [self.expr(T, env, size // 2)]

        def call():
            f, t = self.pick(calls)
            return self.call(f, t, env, size)

        def call_unknown():                     # through a value the compiler cannot see
            f, t = self.pick(calls)
            return self.call(['opaque', f], t, env, size)

        def call_new():
            t = self.fun_type()
            t = (t[0], t[1], t[2], T)
            a, b = self.split(size, 2)
            return self.call(self.procedure(t, env, a, force_lambda=True), t, env, b)

        def apply_():
            f, t = self.pick(calls)
            if 'count' in t[1]:
                return self.call(f, t, env, size)
            return ['apply', f, ['list'] + self.exprs(t[1], env, size)]

        def escape():
            k = self.fresh('k')
            inner = self.mark(env, k, ('fun', (T,), False, self.pick(DATA)), False)
            return ['call/cc', ['lambda', [k]] + self.body(T, inner, size - 2)]

        def case():
            kind = self.pick(['int', 'sym', 'chr', 'str', 'any'])
            pool = {'int': INTS + BIG_INTS, 'sym': SYMBOLS, 'chr': CHARS, 'str': STRINGS,
                    'any': INTS + SYMBOLS + CHARS + STRINGS + ['#t', '#f', '1.', '.5']}[kind]
            n = self.rng.randint(1, 4)
            sizes = self.split(size, n + 2)
            data = self.rng.sample(pool, min(len(pool), 2 * n))
            clauses = [[data[2 * i:2 * i + self.rng.randint(1, 2)] or ['zzz']] + self.body(T, env, sizes[i]) for i in range(n)]
            return ['case', self.expr(kind, env, sizes[-1])] + clauses + [['else', self.expr(T, env, sizes[-2])]]

        def try_():
            c = self.fresh('c')
            a, b = self.split(size, 2)
            thunk = ['lambda', []] + self.body(T, env, a)
            if self.chance(.4):                 # make sure something happens, sometimes deep inside
                thunk = ['lambda', [], self.trap(env), self.expr(T, env, a)]
            return ['try', thunk, ['lambda', [c]] + self.body(T, self.mark(env, c, 'any'), b)]

        def handler():
            c = self.fresh('c')
            a, b = self.split(size, 2)
            inner = self.mark(env, c, 'any')
            return ['with-handler', ['lambda', [c]] + self.body(T, inner, a),
                    ['lambda', [], ['if', self.test(env, 1), ['error', '"went wrong"', self.simple('any', env)],
                                    self.expr(T, env, b)]]]

        def again():                            # come back to a continuation twice
            n, k = self.fresh('again'), self.fresh('saved')
            v = self.fresh()
            a, b, c = self.split(size, 3)
            inner = self.mark(self.hide(env, n, k), v, T)
            return ['let', [[n, '0'], [k, '#f']],
                    ['let', [[v, ['call/cc', ['lambda', ['k'], ['set!', k, 'k'], self.expr(T, self.hide(env, 'k'), a)]]]],
                     ['set!', n, ['+', n, '1']], ['tick'],
                     ['if', ['<', n, self.pick(['2', '3'])],
                      [k, self.expr(T, inner, b)],
                      self.expr(T, inner, c)]]]

        def parameter():
            p = self.fresh('param')
            a, b = self.split(size, 2)
            inner = self.mark(env, p, ('fun', (), False, T), False)
            return ['let', [[p, ['make-parameter', self.simple(T, env)]]],
                    ['parameterize', [[p, self.expr(T, env, a)]]] + self.body(T, inner, b)]

        def when_not_false():
            v = self.fresh('t')
            return ['let', [[v, self.expr(T, env, size // 2)]], ['if', v, v, self.expr(T, env, size // 2)]]

        return self.weighted(
            (5, if_), (2, cond), (5, let), (3, let_star), (3, begin),
            calls and (5, call), calls and (1.5, call_unknown), calls and (1, apply_), (2, call_new),
            (3, lambda: self.letrec(T, env, size)), (4, lambda: self.loop(T, env, size)),
            (1.2, escape), (1.5, case), (2, lambda: self.match(T, env, size)), (1, try_), (.5, handler),
            (.6, again), (.4, parameter), (.5, when_not_false), (.8, lambda: self.unpack(T, env, size)),
            (1.5, lambda: self.closure_group(T, env, size)), (1, lambda: self.assigned_procedure(T, env, size)), (3.5, lambda: self.scan(T, env, size)), (1.2, lambda: self.guarded_loop(T, env, size)),
            (.6, lambda: self.resumed_loop(T, env, size)), (1.5, lambda: self.partial_facts(T, env, size)),
            (.8, lambda: self.assigned_parameters(T, env, size)), (5, lambda: self.everyday(T, env, size)))

    def hide(self, env, *names):
        """env where the names are bound to something that is not for use."""
        new = dict(env)
        for n in names:
            new.pop(n, None)
            new[n] = 'hidden'
        return new

    def binding_type(self):
        return self.fun_type() if self.chance(.25) else self.pick(DATA)

    def body(self, type, env, size):
        """A list of forms: possibly definitions and effects, then the value."""
        if size > 6 and self.chance(.12):
            return self.define_inside(type, env, size)
        if self.chance(.25):
            return self.effects(env, size // 3) + [self.expr(type, env, size - size // 3)]
        return [self.expr(type, env, size)]

    # ---- Procedures

    def lambda_parts(self, type, env, size, count=None):
        """The parameters and body of a procedure of the type. count: whether the first is a count."""
        _, params, rest, result = type
        names = []
        for t in params:
            name = self.fresh('n') if t == 'count' else self.fresh()
            while name in names:
                name = self.fresh('v')
            names.append(name)
        inner = env
        for name, t in zip(names, params):
            inner = self.mark({k: v for k, v in inner.items() if k != name}, name, t)
        formals = names
        if rest:
            r = self.fresh('rest')
            inner = self.mark(inner, r, 'lst')
            formals = names + ['.', r] if names else r
        return formals, names, inner

    def procedure(self, type, env, size, force_lambda=False):
        """An expression whose value is a procedure of this type."""
        candidates = [v for v, t in {**self.globals, **env}.items() if t == type]
        if candidates and not force_lambda and self.chance(.6):
            return self.pick(candidates)
        if not force_lambda and type[1:] in [(('int',), False, 'int'), (('num',), False, 'num')] and self.chance(.3):
            return self.pick(['-', 'small', 'abs', ['curry', '+', '1'], ['compose', 'small', '-']])
        if not force_lambda and len(type[1]) == 2 and type[2:] == (False, 'num') and self.chance(.5):
            return self.pick(['+', '-', '*'])
        if not force_lambda and size > 5 and self.chance(.15):      # a procedure that returns it
            v = self.fresh()
            t = self.pick(DATA)
            inner = self.mark(env, v, t)
            return [['lambda', [v]] + self.effects(inner, 2) + [self.procedure(type, inner, size - 4)], self.expr(t, env, 3)]
        formals, names, inner = self.lambda_parts(type, env, size)
        return ['lambda', formals] + self.body(type[3], inner, size - 1)

    def call(self, f, type, env, size):
        _, params, rest, _ = type
        args = self.exprs(params, env, size)
        if rest:
            args += [self.expr('any', env, 1) for _ in range(self.pick([0, 0, 1, 2, 3, 6]))]
        if self.chance(.004):                   # wrong number of arguments
            args = args[1:] if args and self.chance(.5) else args + ['0']
        return [f] + args

    def recursive_group(self, env, size, n, forms):
        """n procedures that can call each other. Returns their names, types, definitions, and
        the environment to use them in. forms(name, formals, body) makes each definition."""
        types, names = [], []
        for _ in range(n):
            t = self.fun_type()
            types.append(('fun', ('count',) + t[1], t[2], t[3]))
            self.counter += 1
            names.append(f'{self.pick(["f", "g", "h", "walk", "even", "odd"])}{self.counter}')
        outside = env
        for name, t in zip(names, types):
            outside = self.mark(outside, name, t, self.chance(.05))
        definitions = []
        for name, t, s in zip(names, types, self.split(size, n)):
            # Inside, only the count of this procedure may be used, hence no other one is visible.
            inside = {k: ('hidden' if v == 'count' else v) for k, v in outside.items()}
            formals, params, inner = self.lambda_parts(t, inside, s)
            a, b = self.split(s, 2)
            body = [['if', ['<=', params[0], '0'], self.expr(t[3], self.hide(inner, *names, params[0]), min(a, 5)),
                     ['begin', ['tick'], self.expr(t[3], inner, b)]]]
            if self.chance(.3):
                body = self.effects(self.hide(inner, *names), 3) + body
            definitions.append(forms(name, formals, body))
        return names, types, definitions, outside

    def letrec(self, type, env, size):
        a, b = self.split(size, 2)
        n = self.pick([1, 1, 2, 2, 3])
        _, _, bindings, inner = self.recursive_group(env, a, n, lambda f, formals, body: [f, ['lambda', formals] + body])
        return ['letrec', bindings] + [self.expr(type, inner, b)]

    def assigned_procedure(self, type, env, size):
        """A local procedure that gets another value, before or after the only call."""
        self.counter += 1
        f = f'changing{self.counter}'
        t = self.fun_type()
        t = (t[0], t[1], t[2], type)
        a, b, c = self.split(size, 3)
        inner = self.hide(env, f)
        change = ['set!', f, self.procedure(t, inner, a, force_lambda=True)]
        if self.chance(.4):
            change = ['if', self.test(inner, 2), change]
        call = self.call(f, t, inner, c)
        body = self.pick([[change, call], [['let', [['r', call]], change, 'r']], [change, ['note!', call], call]])
        return [self.pick(['let', 'let', 'letrec']), [[f, self.procedure(t, inner, b, force_lambda=True)]]] + body

    def assigned_parameters(self, type, env, size):
        """Recursion whose parameters are assigned, before and after the inner calls."""
        self.counter += 1
        k = self.counter
        name, n, x, y = f'again{k}', f'n{k}', f'x{k}', f'y{k}'
        inner = {x: 'int', y: 'num'}
        number = lambda: self.pick([x, x, y, n, '1', '3', '.5'])
        change = lambda: self.pick([
            ['set!', x, ['small', ['+', x, number()]]], ['set!', y, ['small', ['-', y, number()]]], ['set!', x, y],
            ['if', self.test(inner, 1), ['set!', y, ['small', ['*', y, '2']]]], ['note!', self.pick([x, y])]])
        call = [self.weighted((3, lambda: name), (1, lambda: ['opaque', name])), ['-', n, '1']] + [self.pick([x, y, ['small', ['+', x, '1']]]) for _ in range(2)]
        after = self.pick([['list', x, y, 'r'], ['begin', change(), ['cons', self.pick([x, y]), 'r']], ['cons', ['get'], 'r'],
                           ['begin', ['set-later', '7'], ['cons', self.pick([x, y]), 'r']]])
        body = ['let', [['get', ['lambda', [], self.pick([x, y])]], ['set-later', ['lambda', ['z'], ['set!', self.pick([x, y]), 'z']]]],
                ['let', [['r', call]], after]]
        if self.chance(.5):                     # some calls are in tail position
            body = ['if', ['=', ['remainder', n, '2'], '0'], ['begin', change(), [name] + call[1:]], body]
        body = ['begin', ['tick']] + [change() for _ in range(self.pick([0, 1, 2]))] + [body]
        r = f'r{k}'
        use = ['let', name, [[n, self.pick(['2', '4', '40'])], [x, self.simple('int', env)], [y, self.pick(INTS + FLONUMS)]],
               ['if', ['=', n, '0'], ['list', x, y], body]]
        return ['let', [[r, use]], ['note!', r], self.expr(type, self.mark(env, r, 'any'), size // 2)]

    def closure_group(self, type, env, size):
        """Procedures of one letrec that know each other as values, not only to call: closures
        that contain each other, and the variables around them."""
        self.counter += 1
        n = self.counter
        names = [f'member{n}.{k}' for k in range(self.pick([1, 2, 2, 3]))]
        a, b = self.split(size, 2)
        t = self.pick(DATA)
        shared = f'shared{n}'
        around = self.mark(self.hide(env, *names), shared, 'int', True)
        members = []
        for name in names:
            inner = self.mark(self.hide(around, 'n'), 'x', t)
            other = lambda: self.pick(names)
            through = self.pick([
                ['opaque', other()], ['if', self.test(inner, 2), other(), other()],
                ['vector-ref', ['vector'] + names, ['remainder', 'n', str(len(names))]], ['car', ['list', other(), other()]], other()])
            again = [through, ['-', 'n', '1'], self.expr(t, inner, 3)]
            if self.chance(.2):
                again = ['apply', other(), ['list', ['-', 'n', '1'], 'x']]
            if self.chance(.4):
                again = ['begin', ['set!', shared, ['+', shared, 'n']], again]
            if self.chance(.3):
                again = ['let', [['r', again]], ['list', shared, 'r', self.simple('any', self.hide(inner, 'r'))]]
            members.append([name, ['lambda', ['n', 'x'],
                                   ['if', ['<', 'n', '1'], self.expr('any', inner, max(2, a // len(names))), ['begin', ['tick'], again]]]])
        r = f'r{n}'
        use = self.pick([['map', ['lambda', ['p'], ['p', '3', self.simple(t, env)]], ['list'] + names],
                         [self.pick(names), '4', self.expr(t, around, 2)],
                         ['let', [['v', ['vector'] + names]], [['vector-ref', 'v', '0'], '2', self.simple(t, self.hide(env, 'v'))]]])
        return ['let', [[shared, '1']],
                ['let', [[r, ['letrec', members, use]]], ['note!', r], self.expr(type, self.mark(around, r, 'any'), b)]]

    def define_inside(self, type, env, size):
        a, b = self.split(size, 2)
        definitions, inner = [], env
        for _ in range(self.rng.randint(0, 2)):
            t = self.pick(DATA)
            v = self.fresh('d')
            definitions.append(['define', v, self.expr(t, inner, 3)])
            inner = self.mark(inner, v, t)
        _, _, procedures, inner = self.recursive_group(
            inner, a, self.rng.randint(1, 2), lambda f, formals, body: ['define', self.header(f, formals)] + body)
        return [['let', [], *definitions, *procedures, *self.effects(inner, 2), self.expr(type, inner, b)]]

    def header(self, name, formals):
        return [name] + formals if isinstance(formals, list) else [name, '.', formals]

    def loop(self, type, env, size):
        """A named let with a counter and accumulators, whose types may change on the way."""
        self.counter += 1
        name = f'loop{self.counter}'
        i = self.fresh('i')
        types = [self.pick(['int', 'num', 'flo', 'lst', 'any', 'num', type if not is_fun(type) else 'int'])
                 for _ in range(self.pick([0, 1, 1, 2, 2, 3, 5]))]
        accs = [self.fresh('acc') for _ in types]
        sizes = self.split(size, len(types) + 3)
        inits = [self.expr('int' if t == 'num' and self.chance(.5) else t, env, min(s, 4)) for t, s in zip(types, sizes)]
        inner = self.hide(env, i)
        inner[i] = 'int'
        self.assignable.discard(i)
        for acc, t in zip(accs, types):
            inner = self.mark(inner, acc, t)
        up = self.chance(.5)
        n = self.pick(['1', '2', '3', '4', '8', '20'])
        start, stop, step = ('0', ['>=', i, n], ['+', i, '1']) if up else (n, ['=', i, '0'], ['-', i, '1'])

        def jump(s):
            if self.chance(.3):                 # only move variables around
                return [name, step] + [self.pick([a for a, u in zip(accs, types) if u == t]) for t in types]
            return [name, step] + [['small' if t in ('int', 'num') else 'cut' if t == 'lst' else 'begin', self.expr(t, inner, max(1, s // (len(types) or 1)))]
                                   for t in types]

        def result(s):
            return self.expr(type, inner, s)

        def around(s):                          # a call that is not in tail position
            v = self.fresh('sub')
            after = self.mark(inner, v, type)
            return ['let', [[v, jump(s // 2)]]] + self.body(type, after, s // 2)

        def choose(s, depth):
            if depth == 0 or s < 6:
                return jump(s) if self.chance(.8) else around(s)
            t, a, b = self.split(s, 3)
            return self.weighted(
                (3, lambda: ['if', self.test(inner, t), choose(a, depth - 1), choose(b, depth - 1)]),
                (2, lambda: ['begin'] + self.effects(inner, t) + [choose(a + b, depth - 1)]),
                (.7, lambda: ['if', self.test(inner, t), result(a), choose(b, depth - 1)]),
                (1, lambda: self.let_around(inner, t, lambda e: choose(a + b, depth - 1))))

        body = [['if', stop, result(sizes[-2]), ['begin', ['tick'], choose(sizes[-1], 2)]]]
        if self.chance(.2):
            body = self.effects(inner, 2) + body
        return ['let', name, [[i, start]] + [list(b) for b in zip(accs, inits)]] + body

    # ---- Loops without calls: these are peeled, and their variables kept in registers as doubles

    def tiny(self, type, vars, depth):
        """An expression made of primitives only. vars: name -> type."""
        e = lambda t: self.tiny(t, vars, depth - 1)
        known = [v for v, t in vars.items() if t == type or (type == 'num' and t in ('int', 'flo')) or (type == 'any' and t != 'vec')]
        if self.chance(.02):                    # a mistake
            known = list(vars)
        if known and self.chance(.75 if depth <= 0 else .3):
            return self.pick(known)
        if depth <= 0:
            if type == 'any':
                return self.pick(["'a", "'()", '#f', '"abc"', '1', '2.5'])
            if type == 'num':
                type = self.pick(['int', 'flo'])
            return self.pick(ODD_FLONUMS if self.chance(.1) else FLONUMS) if type == 'flo' else \
                self.pick(BIG_INTS if self.chance(.03) else INTS)
        choose = lambda: ['if', self.tiny_test(vars, depth - 1), e(type), e(type)]
        unknown = [v for v, t in vars.items() if t in ('any', 'num')]
        if type == 'int':
            return self.weighted(
                (4, lambda: [self.pick('+-'), e('int'), e('int')]), (1, lambda: ['*', e('int'), self.pick(['2', '3', '-1'])]),
                (1, lambda: ['bitwise-and', e('int'), self.pick(['1', '255'])]), (1, choose),
                (.5, lambda: ['flonum->fixnum', self.pick(['1.', '-2.', e('flo')])]),
                unknown and (2, lambda: (lambda v: ['if', ['fixnum?', v], v, e('int')])(self.pick(unknown))))
        if type == 'flo':
            return self.weighted(
                (4, lambda: [self.pick('+-*/'), e('flo'), e('flo')]), (2, lambda: [self.pick('+-*'), e('flo'), e('int')]),
                (2, lambda: [self.pick('+-*'), e('num'), e('flo')]), (1, lambda: ['fixnum->flonum', e('int')]), (1, choose),
                (.4, lambda: ['flsqrt', e('flo')]),
                unknown and (2, lambda: (lambda v: ['if', ['flonum?', v], v, e('flo')])(self.pick(unknown))))
        if type == 'num':
            return self.weighted((3, lambda: [self.pick('+-*'), e('num'), e('num')]), (1, choose), (.7, lambda: ['/', e('int'), e('int')]), (1, lambda: e('int')), (1, lambda: e('flo')))
        return self.weighted((3, lambda: e(self.pick(['int', 'flo', 'num']))), (1, choose), (.5, lambda: ['cons', e('any'), "'()"]))

    def tiny_test(self, vars, depth):
        unknown = [v for v, t in vars.items() if t in ('any', 'num')]
        t = self.pick(['int', 'flo', 'num'])
        return self.weighted(
            (3, lambda: [self.pick(['<', '=', '>', '<=', '>=']), self.tiny(t, vars, depth), self.tiny(t, vars, 0)]),
            unknown and (3, lambda: [self.pick(['fixnum?', 'flonum?', 'pair?', 'string?']), self.pick(unknown)]),
            (.5, lambda: [self.pick(['and', 'or']), self.tiny_test(vars, 0), self.tiny_test(vars, 0)]))

    def scan(self, type, env, size):
        """A loop over a vector or a string, or of arithmetic alone."""
        self.counter += 1
        n = self.counter
        name, i, r = f'scan{n}', f'i{n}', f'r{n}'
        a, b = self.split(size, 2)
        kind = self.pick(['vec', 'vec', 'vec', 'str', None])
        data = [f'data{n}'] + ([f'more{n}'] if self.chance(.25) else []) if kind else []
        bindings = [[v, self.expr('any' if self.chance(.04) else kind, env, min(a, 12))] for v in data]
        long = kind == 'vec' and self.chance(.12)       # allocates more than needs no test
        if long:
            bindings[0][1] = ['make-vector', '700', self.pick(ODD_FLONUMS)]
        elif kind == 'vec' and self.chance(.5):         # of numbers, for a change
            bindings[0][1] = ['vector'] + [self.pick(FLONUMS + INTS if self.chance(.8) else ODD_FLONUMS) for _ in range(self.rng.randint(1, 9))]
        length = {'vec': 'vector-length', 'str': 'string-length'}.get(kind)
        end = [length, data[-1]] if kind and self.chance(.85) else self.pick(['2', '5', '9'])
        if self.chance(.15):
            end = ['-', end, '1']
        if self.chance(.3):                     # not computed again each time
            bindings.append([f'end{n}', end])
            end = f'end{n}'
        types = [self.pick(['int', 'flo', 'flo', 'num', 'any']) for _ in range(self.pick([0, 1, 1, 2, 2, 3]))]
        accs = [f'{self.pick(["sum", "x", "y"])}{n}.{k}' for k in range(len(types))]
        vars = {i: 'int', **dict(zip(accs, types))}
        # An accumulator may begin as a fixnum and go on as a flonum.
        inits = [self.tiny('int' if t in ('flo', 'num') and self.chance(.25) else t, {}, 0) for t in types]
        step = self.pick(['1', '1', '1', '2'])
        if self.chance(.65):
            start, more, next = '0', [self.pick(['<', '<', '<', '<', '<=']) if kind else '<', i, end], ['+', i, step]
        else:
            start, more, next = ['-', end, '1'], ['>=', i, self.pick(['0', '0', '0', '1', '-1'])], ['-', i, step]
        if self.chance(.03):
            start = '0.'
        index = lambda: i if self.chance(.85) else self.pick(['0', ['+', i, '1'], ['-', i, '1'], ['bitwise-and', i, '1']])
        ref, put = ('byte-ref', 'byte-set!') if kind == 'str' else ('vector-ref', 'vector-set!')

        def jump(vars):
            if len(accs) > 1 and self.chance(.3):   # exchange them
                return [name, next] + self.rng.sample(accs, len(accs))
            return [name, next] + [self.tiny(t, vars, self.rng.randint(0, 2)) for t in types]

        def result(vars):
            return self.pick(accs + [i, ['vector', i] + accs, self.tiny('any', vars, 1)])

        def body(vars, depth):
            if depth == 0:
                return jump(vars)
            def element():
                self.counter += 1
                x = f'e{self.counter}'
                return ['let', [[x, [ref, self.pick(data), index()]]], body({**vars, x: 'int' if kind == 'str' else 'any'}, depth - 1)]
            def store():
                value = ['bitwise-and', self.tiny('int', vars, 1), '127'] if kind == 'str' else self.tiny('any', vars, 1)
                return ['begin', [put, self.pick(data), index(), value], body(vars, depth - 1)]
            return self.weighted(
                kind and (4, element), kind and (1.5, store),
                (2, lambda: ['if', self.tiny_test(vars, 1), body(vars, depth - 1), body(vars, depth - 1)]),
                (.7, lambda: ['if', self.tiny_test(vars, 1), result(vars), body(vars, depth - 1)]),
                kind and (.15, lambda: ['begin', ['set!', data[0], self.pick([data[-1], ['vector', '1', '2.5'], '#f'])], body(vars, depth - 1)]))

        inside = body(vars, self.rng.randint(1, 3))
        if long:
            inside = ['let', [['w', ['*', [ref, data[0], i], self.pick(['1.', '.5', '-1.'])]]], ['begin', [put, data[0], i, 'w'], inside]]
        loop = ['let', name, [[i, start]] + [list(p) for p in zip(accs, inits)], ['if', more, inside, result(vars)]]
        inner = self.mark(self.hide(env, *data), r, 'any')
        if kind:
            inner[data[0]] = kind
            self.assignable.discard(data[0])
        form = ['let', [[r, loop]], ['note!', r], self.expr(type, inner, b)]
        return ['let*', bindings, form] if bindings else form

    def guarded_loop(self, type, env, size):
        """A loop that is left by a continuation, or whose iterations fail and are caught."""
        self.counter += 1
        n = self.counter
        name, i, acc, k = f'guarded{n}', f'i{n}', f'acc{n}', f'k{n}'
        inner = self.hide(env, i, acc, k)
        inner[i] = 'int'
        self.assignable.discard(i)
        t = self.pick(['int', 'flo', 'num', 'any', 'lst'])
        inner = self.mark(inner, acc, t)
        a, b, c = self.split(size, 3)
        count = self.pick(['2', '5', '12'])
        cut = lambda e: ['cut', e] if t == 'lst' else ['small', e] if t in ('int', 'num') else e
        if self.chance(.5):
            leave = self.mark(inner, k, ('fun', (type,), False, 'any'), False)
            step = ['begin', ['if', self.test(leave, 4), [k, self.expr(type, leave, a)]], [name, ['+', i, '1'], cut(self.expr(t, leave, b))]]
            if self.chance(.4):                 # out of a procedure called by a procedure of the library
                step = ['begin', ['for-each', ['lambda', ['e'], ['if', self.test(self.mark(leave, 'e', 'any', False), 3), [k, self.expr(type, leave, a)]]],
                                  self.expr('lst', inner, 4)],
                        [name, ['+', i, '1'], cut(self.expr(t, leave, b))]]
            wrap = lambda loop: ['call/cc', ['lambda', [k], loop]]
        else:
            fails = self.pick([self.trap(inner), ['if', ['=', ['bitwise-and', i, '1'], '1'], self.trap(inner)], ['vector-ref', ['vector', '1', '2.5'], i]])
            new = ['try', ['lambda', [], fails, self.expr(t, inner, a)], ['lambda', [k], ['note!', k], self.expr(t, inner, b)]]
            step = [name, ['+', i, '1'], cut(new)]
            wrap = lambda loop: loop
        return wrap(['let', name, [[i, '0'], [acc, self.expr(t, env, 2)]],
                     ['if', ['<', i, count], ['begin', ['tick'], step], self.expr(type, inner, c)]])

    def resumed_loop(self, type, env, size):
        """Once the loop is done, go back into the middle of it, some times."""
        self.counter += 1
        n = self.counter
        name, i, acc, k, times = f'resumed{n}', f'i{n}', f'acc{n}', f'k{n}', f'times{n}'
        inner = self.hide(env, i, acc, k, times)
        inner[i] = 'int'
        self.assignable.discard(i)
        t = self.pick(['int', 'flo', 'num', 'any'])
        inner = self.mark(inner, acc, t)
        a, b = self.split(size, 2)
        save = ['call/cc', ['lambda', ['c'], ['if', ['=', i, self.pick(['0', '2', '3'])], ['set!', k, 'c']], self.simple(t, self.hide(env, 'c'))]]
        new = [self.pick('+-'), save, acc] if t != 'any' else ['begin', save, self.expr(t, inner, a)]
        return ['let', [[k, '#f'], [times, '0']],
                ['let', [['r', ['let', name, [[i, '0'], [acc, self.simple(t, env)]],
                                ['if', ['<', i, '5'], ['begin', ['tick'], [name, ['+', i, '1'], new]], acc]]]],
                 ['note!', 'r'], ['set!', times, ['+', times, '1']],
                 ['if', ['and', k, ['<', times, '3']], [k, self.pick([times, '.5', '1e200'] if t != 'int' else [times, '7'])],
                  self.expr(type, self.hide(env, 'r', k, times), b)]]]

    def let_around(self, env, size, inner):
        v, t = self.fresh('w'), self.binding_type()
        return ['let', [[v, self.expr(t, env, size)]], inner(self.mark(env, v, t))]

    # ---- Taking data apart

    def match(self, type, env, size):
        n = self.rng.randint(1, 4)
        sizes = self.split(size, n + 2)
        clauses = []
        for i in range(n):
            names = []
            pattern = self.pattern(2, names)
            inner = env
            for name in names:
                inner = self.mark(inner, name, 'any')
            guard = [['when', self.test(inner, 2)]] if self.chance(.25) else []
            clauses.append([pattern] + guard + self.body(type, inner, sizes[i]))
        subject = self.expr(self.pick(['lst', 'lst', 'any', 'int']), env, sizes[-1])
        return ['match', subject] + clauses + [['_', self.expr(type, env, sizes[-2])]]

    def pattern(self, depth, names):
        def variable():
            self.counter += 1
            names.append(f'{self.pick(NAMES)}{self.counter}')
            return names[-1]
        def pairs():
            p = [self.pattern(depth - 1, names) for _ in range(self.rng.randint(1, 4))]
            return p + ['.', variable()] if self.chance(.3) else p
        return self.weighted(
            (3, variable), (1, lambda: '_'), (1, lambda: self.pick(['1', '2', '0', '#t', '"a"', '#\\a', '1.'])),
            (1, lambda: ['quote', self.pick(SYMBOLS)]), (.5, lambda: []),
            (1, lambda: ['?', self.pick(['fixnum?', 'pair?', 'flonum?', 'procedure?', 'string?', 'null?']), variable()]),
            depth and (5, pairs))

    def partial_facts(self, type, env, size):
        """Operations that prove the type of a value, on some of the paths, then others that
        need it. Often the type is wrong: a check that is missing shows."""
        self.counter += 1
        u, r = f'u{self.counter}', f'r{self.counter}'
        families = {
            'lst': [['car', u], ['cdr', u], ['set-car!', u, '1']], 'vec': [['vector-length', u], ['vector-ref', u, '0'], ['vector-set!', u, '0', '1']],
            'str': [['string-length', u], ['byte-ref', u, '0']], 'num': [['+', u, '1'], ['*', u, '2'], ['<', u, '3'], ['-', u]],
            'flo': [['flfloor', u], ['+', u, '1.5'], ['*', u, u]], 'int': [['quotient', u, '3'], ['bitwise-and', u, '7'], ['+', u, '1'], ['-', '5', u]],
            'rec': [['point-x', u], ['set-point-y!', u, '1'], ['point-z', u]], 'chr': [['char->integer', u]], 'sym': [['symbol->string', u]]}
        tests = [['pair?', u], ['flonum?', u], ['fixnum?', u], ['vector?', u], ['string?', u], ['point?', u], ['null?', u]]
        family = self.pick(list(families))
        value = self.expr(family if self.chance(.55) else self.pick(DATA), env, max(1, size // 4))

        def operation():
            return self.pick(families[family if self.chance(.85) else self.pick(list(families))])

        def test():
            return self.pick([['opaque', self.pick(['#t', '#f'])], ['opaque', self.pick(['#t', '#f'])], self.pick(tests)])

        def piece():
            return self.weighted((3, operation), (2, lambda: self.pick(INTS)), (1, lambda: u), (1, lambda: ['if', test(), operation(), operation()]))

        def steps(k):
            if k == 0:
                return operation()
            return self.weighted(
                (4, lambda: ['let', [['w', ['if', test(), piece(), piece()]]], ['begin', ['note!', 'w'], steps(k - 1)]]),
                (1, lambda: ['begin', piece(), steps(k - 1)]), (1, lambda: ['if', test(), steps(k - 1), steps(k - 1)]),
                (1, lambda: ['let', f'again{self.counter}', [['i', '0'], ['w', u]],
                             ['if', ['<', 'i', self.pick(['1', '3'])], [f'again{self.counter}', ['+', 'i', '1'], piece()], ['begin', ['note!', 'w'], steps(k - 1)]]]))

        def direct():
            """Proven only on the path that is not taken, then used."""
            taken = self.chance(.5)
            idle = self.weighted((3, lambda: self.pick(INTS)), (1, lambda: ['begin', ['note!', '1'], '2']))
            paths = [idle, self.pick(families[family])] if taken else [self.pick(families[family]), idle]
            after = steps(0) if self.chance(.2) else self.pick(families[family])
            return ['let', [['w', ['if', ['opaque', '#t' if taken else '#f']] + paths]], ['begin', ['note!', 'w'], after]]

        if self.chance(.5):
            value = self.expr(self.pick([t for t in DATA if t != family]), env, 3)
            body = direct()
        else:
            body = steps(self.rng.randint(1, 3))
        return ['let', [[r, ['attempt', ['lambda', [], ['let', [[u, ['opaque', value]]], body]]]]], ['note!', r],
                self.expr(type, self.mark(env, r, 'any'), size // 2)]

    def unpack(self, type, env, size):
        """Test the type of something unknown, then use it."""
        a, b, c = self.split(size, 3)
        v = self.fresh('u')
        test, t = self.pick([('fixnum?', 'int'), ('flonum?', 'flo'), ('pair?', 'pair'), ('vector?', 'vec'),
                             ('string?', 'str'), ('symbol?', 'sym'), ('char?', 'chr'), ('point?', 'rec'), ('null?', 'lst')])
        yes = self.mark(env, v, 'lst' if t == 'pair' else t, False)
        extra = [['note!', ['car', v]], ['set-cdr!', v, ['quote', []]]] if t == 'pair' and self.chance(.3) else []
        return ['let', [[v, self.expr('any', env, a)]],
                ['if', [test, v], ['begin'] + extra + [self.expr(type, yes, b)], self.expr(type, self.mark(env, v, 'any'), c)]]

    # ---- One type at a time

    def make_int(self, env, size):
        e = lambda t='int', s=None: self.expr(t, env, s or size // 2)
        two = lambda op: [op] + self.exprs(['int', 'int'], env, size)
        return self.weighted(
            (6, lambda: two(self.pick(['+', '-', '+', '-', '*']))),
            (1, lambda: ['+'] + self.exprs(['int'] * 3, env, size)),
            (1, lambda: ['-', e(s=size - 1)]),
            (2, lambda: ['small', two('*')]),
            (1.5, lambda: [self.pick(['quotient', 'remainder']), e(), self.pick(['1', '3', '-7', '1000', e()])]),
            (2, lambda: two(self.pick(['bitwise-and', 'bitwise-or', 'bitwise-xor', 'wrap+', 'wrap-', 'wrap*']))),
            (1, lambda: [self.pick(['shift-left', 'shift-right']), e(), self.pick(['0', '1', '4', '33', '60'])]),
            (1, lambda: ['vector-length', e('vec', size - 1)]), (1, lambda: ['string-length', e('str', size - 1)]),
            (1, lambda: ['length', e('lst', size - 1)]), (.7, lambda: ['char->integer', e('chr', size - 1)]),
            (.6, lambda: ['flonum->fixnum', ['flfloor', e('flo', size - 2)]]),
            (.7, lambda: self.pick(self.variables({}, 'int') or ['4'])),
            (.5, lambda: ['fold-left', '+', '0', ['filter', 'fixnum?', e('lst')]]),
            (.4, lambda: ['churn', self.pick(['100', '1000', '3000'])]),
            (.5, lambda: ['let', [['s', e('str')]], ['if', ['<', '0', ['string-length', 's']], ['byte-ref', 's', '0'], '0']]))

    def make_flo(self, env, size):
        e = lambda t='flo', s=None: self.expr(t, env, s or size // 2)
        return self.weighted(
            (6, lambda: [self.pick('+-*/')] + self.exprs(['flo', 'flo'], env, size)),
            (3, lambda: [self.pick('+-*')] + self.exprs(self.pick([['flo', 'int'], ['int', 'flo'], ['num', 'flo']]), env, size)),
            (1, lambda: ['fixnum->flonum', e('int', size - 1)]), (.7, lambda: ['flfloor', e(s=size - 1)]),
            (.5, lambda: ['flsqrt', e(s=size - 1)]), (.7, lambda: ['-', e(s=size - 1)]))

    def make_num(self, env, size):
        return self.weighted(
            (5, lambda: [self.pick('+-*')] + self.exprs(['num', 'num'], env, size)),
            (1.5, lambda: ['/', self.expr('num', env, size // 2), self.pick(['2', '3', '4.', '-7'])]),
            (1, lambda: [self.pick(['+', '-', '*', 'max']), ['/', self.expr('int', env, size // 2), self.pick(['2', '3', '-1', '7'])], self.expr('int', env, size // 2)]),
            (2, lambda: self.expr('int', env, size)), (2, lambda: self.expr('flo', env, size)),
            (1, lambda: ['max'] + self.exprs(['num', 'num'], env, size)))

    def make_bool(self, env, size):
        return self.test(env, size)

    def test(self, env, size):
        if size <= 1:
            return self.weighted((3, lambda: self.simple('bool', env)),
                                 (3, lambda: ['<', self.simple('int', env), self.simple('int', env)]),
                                 (2, lambda: [self.pick(['pair?', 'null?', 'fixnum?', 'procedure?']), self.simple('any', env)]))
        compare = ['=', '<', '>', '<=', '>=']
        tests = lambda n: [self.test(env, s) for s in self.split(size, n)]
        return self.weighted(
            (3, lambda: [self.pick(compare)] + self.exprs(['int', 'int'], env, size)),
            (2, lambda: [self.pick(compare)] + self.exprs(['num', 'num'], env, size)),
            (1, lambda: [self.pick(compare)] + self.exprs(['flo', self.pick(['flo', 'int'])], env, size)),
            (.7, lambda: [self.pick(compare)] + self.exprs(['int'] * 3, env, size)),
            (3, lambda: [self.pick(['and', 'or'])] + tests(self.rng.randint(2, 3))), (2, lambda: ['not'] + tests(1)),
            (2, lambda: [self.pick(['pair?', 'null?', 'fixnum?', 'flonum?', 'symbol?', 'string?', 'vector?', 'char?', 'procedure?', 'record?', 'point?']),
                         self.expr('any', env, size - 1)]),
            (1, lambda: ['eq?'] + self.exprs(['sym', 'sym'], env, size)),
            (1, lambda: ['equal?'] + [self.simple('lst', env), self.simple('any', env)]),
            (1, lambda: ['if'] + tests(3)), (1.5, lambda: self.common('bool', env, size)),
            (.5, lambda: [self.pick(['any', 'every']), self.pick(['fixnum?', 'pair?', self.procedure(('fun', ('any',), False, 'bool'), env, size // 2)]),
                          self.expr('lst', env, size // 2)]))

    def make_sym(self, env, size):
        return self.weighted((2, lambda: ['string->symbol', self.expr('str', env, size - 1)]),
                             (1, lambda: self.simple('sym', env)), (2, lambda: self.common('sym', env, size)))

    def make_chr(self, env, size):
        return self.weighted((2, lambda: ['integer->char', ['bitwise-and', self.expr('int', env, size - 2), '127']]),
                             (1, lambda: self.simple('chr', env)), (2, lambda: self.common('chr', env, size)))

    def make_str(self, env, size):
        return self.weighted(
            (3, lambda: ['cut-string', ['string-append'] + self.exprs(['str'] * self.rng.randint(1, 3), env, size)]),
            (1, lambda: ['number->string', self.expr('int', env, size - 1)]),
            (1, lambda: ['symbol->string', self.expr('sym', env, size - 1)]),
            (1, lambda: ['make-string', self.pick(['0', '3', '9', '70']), self.pick(['65', '48'])]),
            (.7, lambda: ['condition->string', self.simple(self.pick(['int', 'flo', 'str', 'sym', 'bool']), env)]))

    def make_vec(self, env, size):
        items = lambda: [self.pick(DATA) for _ in range(self.pick([0, 1, 2, 3, 4, 9]))]
        return self.weighted(
            (3, lambda: ['vector'] + self.exprs(items(), env, size)),
            (1, lambda: ['make-vector', self.pick(['0', '1', '5', '30', '700']), self.expr('any', env, size - 1)]),
            (1, lambda: ['list->vector', self.expr('lst', env, size - 1)]),
            (1, lambda: ['vector-map', self.procedure(('fun', ('any',), False, 'any'), env, size // 2), self.expr('vec', env, size // 2)]))

    def make_lst(self, env, size):
        half = size // 2
        items = lambda: [self.binding_type() for _ in range(self.pick([0, 1, 2, 3, 4, 9]))]
        f = lambda t='any': self.procedure(('fun', ('any',), False, t), env, half)
        return self.weighted(
            (3, lambda: ['cons', self.expr(self.binding_type(), env, half), self.expr('lst', env, half)]),
            (3, lambda: ['list'] + self.exprs(items(), env, size)),
            (1, lambda: ['cut', ['append'] + self.exprs(['lst', 'lst'], env, size)]),
            (2, lambda: ['map', f(), self.expr('lst', env, half)]), (1, lambda: ['filter', f('bool'), self.expr('lst', env, half)]),
            (1, lambda: ['reverse', self.expr('lst', env, size - 1)]), (.7, lambda: ['vector->list', self.expr('vec', env, size - 1)]),
            (.7, lambda: ['cut', ['iota', self.pick(['0', '3', '10'])]]),
            (.7, lambda: self.generate_values(env, size)),
            (1.5, lambda: self.closures_from_loop(env, size)),
            (.7, lambda: ['quasiquote', [self.pick(SYMBOLS), ['unquote', self.expr('any', env, half)], ['unquote-splicing', self.expr('lst', env, half)], '1']]))

    def generate_values(self, env, size):
        y, g = self.fresh('yield'), self.fresh('gen')
        inner = self.mark(env, y, ('fun', ('any',), False, 'any'), False)
        body = [[y, self.expr('any', inner, max(1, size // 3))] for _ in range(self.rng.randint(1, 3))]
        if self.chance(.5):
            body = [['for-each', y, self.expr('lst', env, size // 3)]] + body
        n = self.rng.randint(1, 4)
        return ['let', [[g, ['generator', ['lambda', [y]] + body]]], ['list'] + [[g]] * n]

    def closures_from_loop(self, env, size):
        """Each iteration makes closures over its own variables; then call them all, in order."""
        self.counter += 1
        name, i, l, v = f'loop{self.counter}', f'i{self.counter}', f'l{self.counter}', f'v{self.counter}'
        inner = self.hide(env, i, l, v)
        inner[i] = 'int'
        self.assignable.discard(i)
        inner = self.mark(inner, v, 'int')
        thunk = ['lambda', []] + self.effects(inner, 2) + [self.expr('any', inner, size // 2)]
        make = [name, ['-', i, '1'], ['cons', thunk, l]]
        if self.chance(.4):
            make = ['begin', ['set!', v, ['+', v, '1']], make]
        return ['let', name, [[i, self.pick(['1', '3', '5'])], [l, ['quote', []]]],
                ['if', ['=', i, '0'],
                 ['map', ['lambda', ['f'], self.pick([['f'], ['begin', ['f'], ['f']]])], l],
                 ['let', [[v, ['small', ['*', i, self.expr('int', env, 2)]]]], make]]]

    def make_rec(self, env, size):
        return ['make-point'] + self.exprs([self.pick(DATA) for _ in range(3)], env, size)

    def make_any(self, env, size):
        index = lambda: self.pick(['0', '0', '1', '2', ['bitwise-and', self.expr('int', env, 2), '1']])
        return self.weighted(
            (4, lambda: self.expr(self.pick(DATA[:-1]), env, size)),
            (1, lambda: self.procedure(self.fun_type(), env, size)),
            (1, lambda: ['let', [['v', self.expr('vec', env, size - 3)]],
                         ['if', ['<', '1', ['vector-length', 'v']], ['vector-ref', 'v', ['bitwise-and', self.expr('int', self.hide(env, 'v'), 1), '1']], '#f']]),
            (1, lambda: ['let', [['l', self.expr('lst', env, size - 3)]], ['if', ['pair?', 'l'], [self.pick(['car', 'cdr']), 'l'], "'none"]]),
            (.15, lambda: [self.pick(['car', 'cdr']), self.expr('lst', env, size - 1)]),
            (.15, lambda: ['vector-ref', self.expr('vec', env, size - 2), index()]),
            (1.5, lambda: [self.pick(['point-x', 'point-y', 'point-z']), self.expr('rec', env, size - 1)]),
            (.7, lambda: ['note!', self.expr('any', env, size - 1)]),
            (1, lambda: self.deep(env, size)), (.7, lambda: self.deep_flonums(env)))

    def deep(self, env, size):
        """Recursion deep enough to overflow a region, with work to do on the way back."""
        self.counter += 1
        name, n = f'deep{self.counter}', f'n{self.counter}'
        inner = self.hide(env, n)
        v = self.pick([v for v in env if env[v] in ('int', 'flo', 'num')] or ['1'])
        bottom = self.trap(env) if self.chance(.2) else self.pick([v, '0', '1.', ['churn', '500'], ['vector-length', ['make-vector', '100', '0']]])
        back = self.pick([['+', n, [name, ['-', n, '1']]], ['small', ['+', [name, ['-', n, '1']], v]],
                          ['let', [['r', [name, ['-', n, '1']]]], ['if', ['fixnum?', 'r'], ['bitwise-xor', 'r', n], ['-', 'r', n]]]])
        return ['let', name, [[n, self.pick(['10', '300', '2000', '9000'])]], ['if', ['=', n, '0'], bottom, back]]

    def deep_flonums(self, env):
        """Deep recursion that takes and returns doubles."""
        self.counter += 1
        n = self.counter
        name, i, x = f'deep{n}', f'n{n}', f'x{n}'
        flo = lambda depth=1: self.tiny('flo', {x: 'flo', i: 'int'}, depth)
        again = [name, ['-', i, '1'], flo()]
        back = self.pick([['+', again, flo()], ['*', flo(0), again], ['-', ['+', '1', again], x],
                          ['let', [['r', again]], ['if', ['flonum?', 'r'], ['+', ['*', 'r', '.5'], x], 'r']],
                          ['let', [['r', again]], ['if', ['<', 'r', '1e100'], ['*', 'r', '-1.5'], ['/', 'r', '1e150']]]])
        bottom = self.pick([x, '0', '1.', '1e300', ['begin', ['churn', '500'], x], ['call/cc', ['lambda', ['k'], ['k', x]]]])
        return ['let', name, [[i, self.pick(['3', '40', '2000', '9000'])], [x, self.pick(FLONUMS + ODD_FLONUMS)]], ['if', ['=', i, '0'], bottom, back]]

    # ---- Effects

    def effects(self, env, size):
        return [self.effect(env, max(1, size // 2)) for _ in range(self.pick([1, 1, 2]))]

    def effect(self, env, size):
        here = {**self.globals, **env}
        assigned = [v for v in here if v in self.assignable and here[v] != 'hidden']
        vecs, lsts = self.variables(env, 'vec'), self.variables(env, 'lst')
        recs, strs = self.variables(env, 'rec'), self.variables(env, 'str')

        def assign():
            v = self.pick(assigned)
            return ['set!', v, self.expr(here[v], env, size)]

        def bump():
            v = self.pick([v for v in assigned if here[v] == 'int'] or [None])
            return ['set!', v, ['+', v, '1']] if v else self.effect(env, size)

        def store():
            v = self.pick(vecs)
            return ['if', ['<', '1', ['vector-length', v]], ['vector-set!', v, self.pick(['0', '1']), self.expr('any', env, size)]]

        def store_pair():
            v = self.pick(lsts)
            return ['if', ['pair?', v], ['set-car!', v, self.expr('any', env, size)]]

        def store_byte():
            v = self.pick(strs)
            return ['if', ['<', '0', ['string-length', v]], ['byte-set!', v, '0', ['bitwise-and', self.expr('int', env, size), '127']]]

        return self.weighted(
            assigned and (6, assign), assigned and (3, bump), vecs and (2, store), lsts and (1, store_pair),
            recs and (2, lambda: [self.pick(['set-point-x!', 'set-point-z!']), self.pick(recs), self.expr('any', env, size)]),
            strs and (1, store_byte),
            (3, lambda: ['note!', self.expr(self.pick(DATA), env, size)]),
            (1, lambda: ['when', self.test(env, size), self.effect(env, size)]),
            (.5, lambda: ['for-each', self.procedure(('fun', ('any',), False, 'any'), env, size), self.simple('lst', env)]),
            (.2, lambda: ['churn', self.pick(['200', '2000'])]))

    def trap(self, env):
        """Something that fails, unless we are lucky."""
        x = self.simple('any', env)
        return self.pick([
            ['car', x], ['vector-ref', ['vector', '1', '2'], self.simple('int', env)], ['+', '1', x], ['vector-length', x],
            ['error', '"on purpose"', x], ['raise', x], ['point-y', x], ['set-point-y!', x, '1'], ['quotient', '1', '0'],
            ['*', '1152921504606846975', self.simple('int', env)], ['+', '1152921504606846975', self.simple('int', env)],
            ['unbound-variable', x], [x, '1'], ['byte-ref', '"abc"', self.simple('int', env)], ['set-car!', x, '1'],
            ['string-length', x], ['<', x, '1'], ['char->integer', x], [['lambda', ['a', 'b'], 'a'], x],
            ['apply', ['opaque', 'cons'], ['list', x]], ['vector-set!', ['opaque', x], '0', '1'],
            ['shift-left', '1', self.simple('int', env)], ['flonum->fixnum', self.simple('flo', env)]])

    # ---- The whole case

    def case(self):
        while True:                             # a few would be enormous
            forms = self.any_case()
            if size(forms) < 1500:
                return forms
            self.globals, self.assignable, self.with_ks, self.makers = {}, set(), [], []

    def higher_order(self):
        """A global procedure that calls its parameter: the compiler makes a copy for each known
        procedure it is given, and turns its recursion into a loop if it can."""
        self.counter += 1
        name = f'h{self.counter}@'
        given, result = self.pick(DATA), self.pick(DATA)
        f, l, n, x = 'f', 'l', 'n', 'x'
        over_list = self.chance(.5)
        if over_list:
            given = 'any'
        type = ('fun', (given,), False, result)
        value = [f, ['car', l]] if over_list else [f, x]
        fixed = f if self.chance(.85) else ['lambda', ['y'], [f, 'y']]      # or a new one each time
        accumulates = self.chance(.5)
        acc = 'acc'
        env = {x: given} if not over_list else {}
        if accumulates:
            new = self.pick([['cons', value, acc], ['begin', value, acc], ['if', value, acc, x if not over_list else ['car', l]], ['cut', ['list', acc, value]]])
            again = [name, fixed] + ([['cdr', l]] if over_list else [['-', n, '1'], x]) + [new]
            if self.chance(.2):                 # but not always a tail call
                again = ['begin', again, acc]
            done, returns = acc, 'any'
        else:
            again = [name, fixed] + ([['cdr', l]] if over_list else [['-', n, '1'], x])
            again = self.pick([['cons', value, again], ['begin', ['note!', value], again], ['if', value, again, "'()"],
                               ['let', [['v', value]], ['cons', 'v', again]], ['let', [['r', again]], ['cons', value, 'r']]])
            done, returns = ["quote", []], 'lst'
        if self.chance(.1):
            again = ['begin', ['if', self.test(env, 2), ['set!', f, ['compose', f, ['lambda', ['z'], 'z']]]], again]
        params = [f] + ([l] if over_list else [n, x]) + ([acc] if accumulates else [])
        self.globals[name] = ('fun', (type,) + (('lst',) if over_list else ('small-count', given)) + (('any',) if accumulates else ()), False, returns)
        return ['define', [name] + params, ['if', ['pair?', l] if over_list else ['<', '0', n], again, done]]

    def passed_on(self):
        """A global procedure that calls itself with parameters of its own as they are, but
        assigns them. Closures and the work after the inner call show whose they are."""
        self.counter += 1
        name = f'on{self.counter}@'
        type = ('fun', ('int',), False, 'int')
        change = self.pick([['set!', 'p', ['small', ['+', ['f', 'p'], 'n']]], ['set!', 'p', ['small', ['+', 'p', '1']]],
                            ['if', ['=', 'n', '2'], ['set!', 'p', "'two"]], ['set!', 'f', ['compose', 'f', ['lambda', ['z'], ['small', ['+', 'z', '1']]]]]])
        keep = ['cons', self.pick([['lambda', [], 'p'], ['lambda', [], ['f', 'p']], ['lambda', [], ['set!', 'p', ['small', ['+', 'p', '1']]], 'p'], 'p']), 'l']
        again = [name, 'f', self.pick(['p', 'p', 'p', ['small', ['+', 'p', '1']]]), ['-', 'n', '1'], keep]
        body = self.pick([[change, again], [change, again], [['let', [['r', again]], change, ['cons', 'p', 'r']]]])
        done = ['map', ['lambda', ['g'], ['if', ['procedure?', 'g'], ['attempt', 'g'], 'g']], 'l']
        self.globals[name] = ('fun', (type, 'int', 'small-count', 'lst'), False, 'lst')
        return ['define', [name, 'f', 'p', 'n', 'l'], ['if', ['<', '0', 'n'], ['begin', ['tick']] + body, done]]

    def read_early(self):
        """Globals that procedures read before the definitions have run, and after. Each read
        must test for that, whatever other procedures or other paths have read before."""
        self.counter += 1
        n = self.counter
        late = [f'late{n}.{k}@' for k in range(self.pick([1, 1, 2, 3]))]
        types = [self.pick(['int', 'flo', 'num', 'any', 'lst', 'vec']) for _ in late]
        reads = lambda: self.pick(late)
        def use():
            v = reads()
            return self.pick([v, v, ['+', v, '1'], ['list', v, reads()], ['if', ['pair?', v], ['car', v], v], ['eq?', v, "'a"],
                              ['if', 'x', v, "'no"], ['if', 'x', "'no", ['list', v, v]], ['begin', v, "'read"],
                              ['if', ['if', 'x', v, '#f'], reads(), v], ['let', [['y', v]], ['if', 'x', 'y', '0']],
                              ['map', ['lambda', ['y'], ['if', 'y', v, 'y']], ['list', 'x', '#t']], [['lambda', [], v]],
                              ['let', 'loop', [['i', '0'], ['s', '0']], ['if', ['<', 'i', '3'], ['loop', ['+', 'i', '1'], ['+', 's', v]], 's']],
                              ['vector-length', v]])
        out, readers, results = [], [], []
        def procedures(count):
            for _ in range(count):
                name = f'reader{n}.{len(readers)}@'
                body = [use()] if self.chance(.6) or not readers else [self.pick([
                    ['list', [self.pick(readers), 'x'], use()], ['begin', ['attempt', ['lambda', [], [self.pick(readers), 'x']]], use()]])]
                out.append(['define', [name, 'x']] + body)
                readers.append(name)
        def calls():
            name = f'early{n}.{len(results)}@'
            chosen = [self.pick(readers) for _ in range(self.rng.randint(1, 4))]
            out.append(['define', name, ['list'] + [['attempt', ['lambda', [], [f, self.pick(['#t', '#f'])]]] for f in chosen]])
            results.append(name)
        procedures(self.rng.randint(2, 4))
        calls()
        for name, t in zip(late, types):
            out.append(['define', name, self.simple(t, {})])
            if self.chance(.3):
                procedures(1)
            if self.chance(.6):
                calls()
        calls()
        if self.chance(.2):                     # then the compiler does not know its value
            out.append(['define', [f'change{n}@'], ['set!', reads(), '0']])
        for name, t in zip(late + results, types + ['lst'] * len(results)):
            self.globals[name] = t
        return out

    def any_case(self):
        out = []
        for _ in range(self.rng.randint(0, 3)):                     # variables
            self.counter += 1
            name, t = f'g{self.counter}@', self.pick(DATA)
            out.append(['define', name, self.simple(t, {})])
            self.globals[name] = t
            if self.chance(.7):
                self.assignable.add(name)
        if self.chance(.2):
            out += self.read_early()
        if self.chance(.35):
            out += self.top_level()
        for _ in range(self.pick([0, 1, 1, 2])):
            out.append(self.pick([self.global_with_continuations, self.global_returning])())
        for _ in range(self.rng.randint(0, 3)):                     # procedures, some recursive
            self.counter += 1
            name, t, size = f'f{self.counter}@', self.fun_type(), self.rng.randint(1, 18)
            if self.chance(.4):
                t = ('fun', ('count',) + t[1], t[2], t[3])
                formals, params, inner = self.lambda_parts(t, {}, size)
                self.globals[name] = t
                rest = self.expr(t[3], inner, size)
                del self.globals[name]
                body = [['if', ['<=', params[0], '0'], self.expr(t[3], self.hide(inner, params[0]), 3), ['begin', ['tick'], rest]]]
            else:
                formals, params, inner = self.lambda_parts(t, {}, size)
                body = self.body(t[3], inner, size)
            out.append(['define', self.header(name, formals)] + body)
            self.globals[name] = t
            if self.chance(.35):
                out.append(self.higher_order())
            if self.chance(.35):
                out.append(self.passed_on())
        changes = []
        for name, t in self.globals.items():                        # the compiler must not trust these
            if is_fun(t) and not any(p == 'count' or p == 'small-count' or is_fun(p) for p in t[1]) and self.chance(.12):
                changes.append(['set!', name, ['lambda', self.lambda_parts(t, {}, 5)[0], self.simple(t[3], {})]])
        # Several values, and in the end the variables: what goes wrong should show.
        values = [self.expr(self.binding_type(), {}, self.pick([5, 10, 20, 35])) for _ in range(self.rng.randint(1, 3))]
        # What needs luck to show a mistake gets more chances here, where it always runs.
        values += [self.pick([self.partial_facts, self.partial_facts, self.closure_group, self.assigned_procedure, self.assigned_parameters, self.scan])('int', {}, 4)
                   for _ in range(self.pick([1, 2, 3]))]
        values += [['attempt', ['lambda', [], self.pick([self.with_continuations, self.returned_procedure])({})]] for _ in range(2)]
        values += [['attempt', ['lambda', [], [name, ['lambda', ['z'], ['small', ['+', 'z', '1']]], '1', '4', "'()"]]]
                   for name in self.globals if name.startswith('on')]
        variables = [v for v, t in self.globals.items() if not is_fun(t)]
        out.append(['define', ['test@']] + self.effects({}, 6) + changes + [['list'] + values + variables])
        return out


if __name__ == '__main__':
    import sys
    for number in map(int, sys.argv[1:]):
        print('\n'.join(text(form, number) for form in Generator(number).case()))
