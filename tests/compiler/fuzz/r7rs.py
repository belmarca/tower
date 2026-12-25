"""Random programs in R7RS: exact numbers, control, macros, data.

    case = R7RSGenerator(number).case()

A case is a list of definitions as in generate.py. Its outcome is compared with
that of another Scheme, so programs stay in what the report settles. The order of
evaluation of arguments is open: what has an effect or raises something of ours is
bound by let*. Other things to stay away from are said where they matter.
"""
import random

from generate import Generator
from macros import Macros

SMALL = ['0', '1', '-1', '2', '3', '-3', '7', '10', '12', '-100', '255']
EDGE = ['1152921504606846975', '-1152921504606846976', '1152921504606846976', '-1152921504606846977', '536870912', '4294967296', '-4294967295',
        '9007199254740992', '9007199254740993', '9223372036854775807', '-9223372036854775808', '18446744073709551616']
BIG = ['1267650600228229401496703205376', '-1267650600228229401496703205375', '100000000000000000000000000000000000000000',
       '340282366920938463463374607431768211455', '-79228162514264337593543950336', '6366805760909027985741435139224001']
RATIOS = ['1/2', '-1/3', '7/2', '-5/2', '22/7', '1152921504606846975/2', '1/1152921504606846977', '-100000000000000000000/3']
FLONUMS = ['0.0', '1.0', '-1.5', '0.5', '2.5', '-3.0', '100.0', '1e10', '1e18', '1152921504606846976.0', '1e22', '1e-5', '-2.5e-7', '0.1']


class R7RSGenerator(Macros, Generator):
    def case(self):
        self.definitions, self.results, self.actors = [], [], []
        self.local_macros = {}
        for part in self.rng.sample([self.numbers_part, self.control_part, self.macros_part, self.data_part], self.pick([1, 2, 2])):
            part()
        return self.definitions + [['define', ['test@'], ['list'] + self.results]]

    def name(self, base):
        self.counter += 1
        return f'{base}{self.counter}@'

    def local(self, base):
        self.counter += 1
        return f'{base}{self.counter}'

    core = False

    # ---- Numbers. Types: int (exact integer), exact, flo, num, bool
    # The sign of a zero is open where exact and inexact numbers meet: nothing may depend on it.

    def number(self, type):
        return self.pick({'int': SMALL + SMALL + EDGE + BIG, 'exact': SMALL + EDGE + BIG + RATIOS * 2, 'flo': FLONUMS,
                          'num': SMALL + SMALL + EDGE + BIG + RATIOS + FLONUMS}[type])

    def num(self, type, vars, depth):
        """vars: name -> type."""
        fits = {'int': ('int',), 'exact': ('int', 'exact'), 'flo': ('flo',), 'num': ('int', 'exact', 'flo', 'num')}[type]
        known = [v for v, t in vars.items() if t in fits]
        if known and self.chance(.75 if depth <= 0 else .25):
            return self.pick(known)
        if depth <= 0:
            return self.number(type)
        e = lambda t: self.num(t, vars, depth - 1)
        choose = lambda: ['if', self.compare(vars, depth - 1), e(type), e(type)]
        def bind():
            v, t = self.local('n'), self.pick(['int', 'num', type])
            return ['let', [[v, self.num(t, vars, depth - 1)]], self.num(type, {**vars, v: t}, depth - 1)]
        nonzero = lambda: self.pick([n for n in SMALL + EDGE + BIG if n != '0'])
        common = [(3.5, lambda: [self.pick('+-'), e(type), e(type)]), (1.5, lambda: self.product(type, e(type), e(type))), (1, lambda: ['+', e(type), e(type), e(type)]),
                  (.7, lambda: ['-', e(type)]), (.5, lambda: ['abs', e(type)]), (.5, lambda: ['square', e(type)]), (1, choose), (1, bind)]
        if type == 'int':
            return self.weighted(*common,
                (3, lambda: [self.pick(['quotient', 'remainder', 'modulo', 'floor-quotient', 'floor-remainder', 'truncate-quotient']), e('int'), self.pick([nonzero(), e('int')])]),
                (1, lambda: [self.pick(['gcd', 'lcm', 'max', 'min']), e('int'), e('int')]), (1, lambda: ['expt', e('int'), self.pick(['0', '1', '2', '3', '7'])]),
                (1, lambda: [self.pick(['numerator', 'denominator', 'floor', 'ceiling', 'round', 'truncate']), e('exact')]),
                (.7, lambda: ['exact', [self.pick(['floor', 'round', 'truncate', 'ceiling']), e('num')]]),
                not self.core and (.5, lambda: ['call-with-values', ['lambda', [], ['exact-integer-sqrt', ['abs', e('int')]]], ['lambda', ['s', 'r'], self.pick(['s', 'r'])]]),
                not self.core and (.4, lambda: ['let-values', [[['q', 'r'], [self.pick(['floor/', 'truncate/']), e('int'), nonzero()]]], self.pick(['q', 'r', ['-', 'q', 'r']])]))
        if type == 'exact':
            return self.weighted(*common, (3, lambda: ['/', e('exact'), self.pick([nonzero(), e('exact')])]), (1, lambda: e('int')),
                (1, lambda: ['exact', e('flo')]), (.6, lambda: ['expt', e('exact'), self.pick(['0', '2', '3'])]), (.5, lambda: [self.pick(['max', 'min']), e('exact'), e('exact')]))
        if type == 'flo':
            return self.weighted(*common, (2, lambda: [self.pick('+-'), e('flo'), e('num')]), (2, lambda: [self.pick('+-'), e('num'), e('flo')]),
                (2, lambda: ['/', e('flo'), ['not-zero', e('flo')]]), (2, lambda: ['inexact', e('num')]), (.7, lambda: ['sqrt', ['abs', e('flo')]]),
                (.7, lambda: [self.pick(['floor', 'ceiling', 'round', 'truncate']), e('flo')]))
        return self.weighted(*common, (2, lambda: e('int')), (2, lambda: e('exact')), (2, lambda: e('flo')))

    def product(self, type, a, b):
        """An exact 0 times a flonum may be 0 or 0.0."""
        if type != 'num':
            return ['*', a, b]
        x, y = self.local('x'), self.local('y')
        return ['let', [[x, a], [y, b]], ['if', ['or', ['eqv?', x, '0'], ['eqv?', y, '0']], "'zero" if self.chance(.1) else '0', ['*', x, y]]]

    def compare(self, vars, depth):
        e = lambda t: self.num(t, vars, depth)
        return self.weighted(
            (5, lambda: [self.pick(['=', '<', '>', '<=', '>=']), e('num'), e('num')]), (1, lambda: ['<', e('num'), e('num'), e('num')]),
            (2, lambda: [self.pick(['zero?', 'positive?', 'negative?', 'integer?', 'exact?', 'exact-integer?', 'inexact?', 'rational?']), e('num')]),
            (1, lambda: [self.pick(['even?', 'odd?']), e('int')]), (1, lambda: [self.pick(['eqv?', 'equal?']), e('exact'), e('num')]))

    def numbers_part(self):
        """Each procedure gets many arguments: one code for fixnums, big ones, ratios, flonums."""
        for _ in range(self.pick([1, 2, 2, 3])):
            f, types = self.name('num'), [self.pick(['int', 'exact', 'num', 'num', 'flo']) for _ in range(self.pick([1, 2, 2, 3]))]
            params = ['x', 'y', 'z'][:len(types)]
            vars, depth = dict(zip(params, types)), self.pick([1, 2, 2, 3])
            body = self.weighted(
                (6, lambda: self.num(self.pick(['int', 'exact', 'flo', 'num', 'num']), vars, depth)), (1.5, lambda: self.compare(vars, depth)),
                (3, lambda: self.number_loop(vars)), (1.5, lambda: self.number_text(vars)))
            self.definitions.append(['define', [f] + params, body])
            arguments = [['list'] + [self.number(t) for t in types] for _ in range(self.pick([4, 8, 12]))]
            self.results.append(['try-all', f, ['list'] + arguments])

    def number_loop(self, vars):
        """Variables that grow out of the fixnums, or become ratios or flonums, on the way."""
        a, b = self.local('a'), self.local('b')
        inner = {**vars, a: self.pick(['int', 'num', 'exact']), b: self.pick(['int', 'num', 'flo'])}
        step = lambda v: self.weighted((2, lambda: [self.pick('+-'), v, self.pick(['i', '3', '1.5', '1/2', self.number('int')])]), (1.5, lambda: ['*', v, self.pick(['3', '-1/2', '1048576'])]),
                                       (.5, lambda: self.product('num', v, self.pick(['i', '1.5']))),
                                       (1, lambda: [self.pick('+-'), a, b]), (1, lambda: self.num(inner[v], {**inner, 'i': 'int'}, 1)))
        return ['let', 'loop', [['i', '0'], [a, self.num(inner[a], vars, 0)], [b, self.num(inner[b], vars, 0)]],
                ['if', ['<', 'i', self.pick(['3', '8', '20'])],
                 ['loop', ['+', 'i', '1'], ['bounded', step(a)], ['bounded', step(b)]] , ['list', a, b, self.compare(inner, 0)]]]

    def number_text(self, vars):
        e = lambda t: self.num(t, vars, 1)
        return self.pick([lambda: ['digits', e('exact')], lambda: ['digits', e('exact'), self.pick(['2', '8', '16', '10'])], lambda: ['reads-back?', e('num')],
                          lambda: ['string->number', ['number->string', e('num')]], lambda: ['string->number', ['number->string', e('int'), '16'], '16'],
                          lambda: ['string->number', self.pick(['"1/2"', '"-7/21"', '"1e3"', '"#xff"', '"#e1.25"', '"#i1/4"', '"+5"', '"-"', '"abc"', '"1/0"', '"1.5.2"', '""', '"#b102"',
                                                                '"123456789012345678901234567890"', '"-1.25e-3"'])]])()

    # ---- Control. Everything that has an effect is in a sequence.

    def control_part(self):
        self.parameters = []
        for _ in range(self.pick([1, 1, 2])):
            p = self.name('param')
            self.parameters.append(p)
            self.definitions.append(['define', p, ['make-parameter', self.pick(['1', "'(p)"])]
                                     + self.pick([[], [['lambda', ['x'], ['list', "'converted", 'x']]]])])
        for _ in range(self.pick([0, 1, 1])):
            f = self.name('act')
            self.definitions.append(['define', [f, 'x', 'k'], ['tick'], self.control({'x': 'any', 'k': 'escape'}, 3)])
            self.actors.append(f)
        for _ in range(self.pick([1, 2, 3])):
            self.results.append(['attempt', ['lambda', [], self.control({}, self.pick([3, 4, 5]))]])
        # In a list, but the order is open: so one after the other.
        self.results = self.in_order(self.results)

    def in_order(self, values):
        names = [self.local('r') for _ in values]
        return [['let*', [[n, v] for n, v in zip(names, values)], ['list'] + names]]

    def internal_values(self, a, b, producer, body):
        """Gambit has no define-values inside of a body."""
        return ['cond-expand', ['tower', ['let', [], ['define-values', [a, b], producer], body]],
                ['else', ['call-with-values', ['lambda', [], producer], ['lambda', [a, b], body]]]]

    def atom(self, env):
        """No effect, no error."""
        known = [v for v, t in env.items() if t == 'any']
        if known and self.chance(.6):
            return self.pick(known)
        return self.weighted((4, lambda: self.pick(["'a", "'b", '1', '2', '"s"', "'()", '#f', '#t', "'(1 2)", '1/2'])),
                             (2, lambda: [self.pick(self.parameters)]), (.7, lambda: ['list', self.pick(known or ['0']), [self.pick(self.parameters)]]))

    def raising(self, env):
        a = self.atom(env)
        return self.pick([['raise', a], ['raise', a], ['raise', ['list', "'a", a]], ['error', '"ours"', a, '1'], ['raise-continuable', a], ['raise-continuable', ['cons', "'back", a]],
                          ['car', "'()"], ['vector-ref', ['vector', '1'], ['opaque', '5']], ['+', "'a", '1'], [['opaque', '5']]])

    def control(self, env, depth):
        """An expression with effects."""
        c = lambda env=env: self.control(env, depth - 1)
        escapes = [v for v, t in env.items() if t == 'escape']
        atom = lambda env=env: self.atom(env)
        leave = lambda: [self.pick(escapes), atom()]
        if depth <= 0:
            return self.weighted((3, atom), (2, lambda: ['note!', atom()]), (1.2, lambda: self.raising(env)), escapes and (1.5, leave))

        def wind():
            n = self.local('w')
            side = lambda what: ['lambda', [], ['note!', f"'{what}{n}"]] + ([[self.pick(self.parameters)]] if self.chance(.2) else []) \
                + ([['note!', [self.pick(self.parameters)]]] if self.chance(.3) else [])
            return ['dynamic-wind', side('in'), ['lambda', [], c()], side('out')]

        def call_cc():
            k = self.local('k')
            return [self.pick(['call/cc', 'call-with-current-continuation']), ['lambda', [k], c({**env, k: 'escape'})]]

        def again():
            """Come back into something that has been left."""
            k, n, v = self.local('saved'), self.local('n'), self.local('v')
            inner = {**env, v: 'any'}
            first = ['call/cc', ['lambda', ['here'], ['set!', k, 'here'], c()]]
            if self.chance(.5):
                first = ['parameterize', [[self.pick(self.parameters), atom()]], ['let', [['got', first]], ['note!', ['list', "'got", 'got', [self.pick(self.parameters)]]]]]
            elif self.chance(.7):               # through several at once, too: in which order?
                for i in range(self.pick([1, 2, 2, 3])):
                    p = [self.pick(self.parameters)]
                    first = ['dynamic-wind', ['lambda', [], ['note!', ['list', f"'again{i}", p]]], ['lambda', [], first], ['lambda', [], ['note!', ['list', f"'gone{i}", p]]]]
                    if self.chance(.3):
                        first = ['parameterize', [[self.pick(self.parameters), atom()]], first]
            return ['let', [[k, '#f'], [n, '0']],
                    ['let', [[v, first]], ['tick'], ['set!', n, ['+', n, '1']], ['note!', v],
                     ['if', ['and', k, ['<', n, self.pick(['2', '3'])]], [k, atom(inner)], self.control(inner, depth - 2)]]]

        def guard():
            e = self.local('e')
            inner = {**env, e: 'condition'}
            seen = ['list', "'caught", ['problem', e]]
            clauses = self.rng.sample([[['symbol?', e], seen], [['string?', e], seen], [['error-object?', e], seen], [['pair?', e], c()], [['and', ['pair?', e], ['assq', "'a", ['list', e]]], '=>', 'cdr'],
                                       [['memv', e, "'(1 2)"]], [['eq?', e, "'a"], ['note!', "'was-a"], ['raise', self.pick([e, "'b"])]], [['number?', e], c()],
                                       [['begin', ['note!', "'tried"], '#f'], '0']], self.pick([1, 1, 2, 3]))
            if self.chance(.4):
                clauses.append(['else', self.pick([seen, c()])])
            # Whether an error of the system is an error object is open.
            clauses = [cl if cl[0] != ['error-object?', e] else [['user-error?', e], seen] for cl in clauses]
            return ['guard', [e] + clauses] + ([['note!', "'body"]] if self.chance(.3) else []) + [self.pick([c(), c(), self.raising(env)])]

        def handler():
            """A handler that returns to raise-continuable only. (After `raise` there is a second error; Gambit hangs.)"""
            e, k = self.local('e'), self.local('k')
            inner = {**env, k: 'escape'}
            body = ['cond', [['and', ['pair?', e], ['eq?', ['car', e], "'back"]], self.pick([['list', "'returned", ['cdr', e]], c()])],
                    ['else', self.pick([['raise', e], [k, ['list', "'left", ['problem', e]]], ['begin', ['note!', "'in-handler"], [k, atom()]]])]]
            back = ['raise-continuable', ['cons', "'back", atom()]]
            return ['call/cc', ['lambda', [k], ['with-exception-handler', ['lambda', [e], ['note!', ['problem', e]], body],
                                                ['lambda', [], self.pick([c(inner), ['let', [['r', back]], ['note!', 'r'], c(inner)], self.raising(inner)])]]]]

        def parameterize():
            n = min(len(self.parameters), self.pick([1, 1, 2]))
            return ['parameterize', [[p, atom()] for p in self.rng.sample(self.parameters, n)], ['note!', [self.pick(self.parameters)]], c()]

        def sequence():
            names, inner, bindings = [self.local('v') for _ in range(self.pick([1, 2, 2]))], dict(env), []
            for v in names:
                bindings.append([v, self.control(inner, depth - 1)])
                inner[v] = 'any'
            return ['let*', bindings, self.control(inner, depth - 1)]

        def values():
            a, b = self.local('a'), self.local('b')
            inner = {**env, a: 'any', b: 'any'}
            producer = ['begin', c(), ['values', atom(), atom()]]
            body = lambda: self.control(inner, depth - 1)
            return self.pick([
                lambda: ['call-with-values', ['lambda', [], producer], ['lambda', [a, b], body()]], lambda: ['let-values', [[[a, b], producer]], body()],
                lambda: ['let*-values', [[[a], ['values', atom()]], [b, producer]], body()], lambda: self.internal_values(a, b, producer, body()),
                lambda: ['call-with-values', ['lambda', [], producer], ['case-lambda', [[a], '0'], [[a, b], body()]]]])()

        def lazy():
            p = self.local('promise')
            return ['let', [[p, self.pick([['delay', c()], ['delay-force', ['delay', c()]], ['make-promise', atom()]])]],
                    ['let*', [['x1', ['attempt', ['lambda', [], ['force', p]]]], ['x2', ['attempt', ['lambda', [], ['force', p]]]]], ['list', 'x1', 'x2']]]

        def each():
            x = self.local('x')
            inner = {**env, x: 'any'}
            return self.pick([
                lambda: ['begin', ['for-each', ['lambda', [x], self.control(inner, depth - 1)], "'(1 a #f)"], "'for-each"],
                lambda: ['begin', ['vector-for-each', ['lambda', [x], ['note!', x], self.control(inner, depth - 2)], "#(1 b)"], "'vector"],
                lambda: ['do', [[x, '0', ['+', x, '1']]], [['=', x, '3'], c()], self.control(inner, depth - 2)],
                lambda: ['let', 'walk', [[x, "'(1 2)"]], ['if', ['pair?', x], ['let*', [['r', self.control(inner, depth - 2)], ['s', ['walk', ['cdr', x]]]], ['cons', 'r', 's']], "'()"]]])()

        return self.weighted(
            (3, wind), (3, call_cc), (2, again), (3, guard), (2, handler), (2.5, parameterize), (3, sequence), (1.5, values), (.8, lazy), (1.5, each),
            (1, lambda: ['if', atom(), c(), c()]), (1, lambda: ['begin', c(), c()]), (1.2, lambda: self.raising(env)), escapes and (1.5, leave),
            self.actors and (1.5, lambda: [self.pick(self.actors), atom(), self.pick(escapes + ['list'])]))

    # ---- Data: the library, with arguments that are often a little wrong. But lists are lists:
    # what procedures do with others is open, and tower does not always complain.

    def data_part(self):
        for _ in range(self.pick([2, 4, 6])):
            f, value = self.name('data'), self.data(self.pick(['str', 'str', 'lst', 'vec', 'chr', 'bytes', 'bool', 'int']), 3)
            self.definitions.append(['define', [f], value])
            self.results.append(['attempt', f])

    def data(self, type, depth):
        e = lambda t: self.data(t, depth - 1)
        if depth <= 0 or self.chance(.1):
            return self.pick({
                'str': ['""', '"abc"', '"Hello, World"', '"stra\\xdf;e"', '"\\x3bb;x.\\x3b1;"', '"\\x1f600;!"', '"a\\tb\\\\c\\"d"', '"zebra"'],
                'lst': ["'()", "'(1 2 3)", "'(a (b . c) \"d\")", "'(3 1 2 1)", "(list #\\a 2.5 1/2)", "'((a . 1) (b . 2))"], 'vec': ["'#()", "'#(1 2 3)", "(vector 'a \"b\" #\\c)"],
                'chr': ['#\\a', '#\\Z', '#\\space', '#\\0', '#\\xdf', '#\\x3a3', '#\\x1f600'], 'bytes': ["'#u8()", "'#u8(1 2 255)", '(bytevector 65 206 187)'],
                'bool': ['#t', '#f'], 'int': ['0', '1', '1', '2', '3', '5', '-1'], 'sym': ["'a", "'b", "'|two words|"]}[type])
        n = lambda: self.pick(['0', '1', '2', '3', e('int')])
        some = lambda type: [self.data(type, 0) for _ in range(self.pick([1, 2, 3]))]
        return self.pick({
            'str': [
                lambda: ['string-append', e('str'), e('str')], lambda: ['substring', e('str'), n(), n()], lambda: ['string-copy', e('str'), n()], lambda: ['list->string', ['string->list', e('str'), n()]],
                lambda: ['string-map', self.pick(['char-upcase', 'char-downcase']), e('str')], lambda: [self.pick(['string-upcase', 'string-downcase', 'string-foldcase']), self.pick(['"Abc"', '"xyZ"'])],
                lambda: ['symbol->string', ['string->symbol', e('str')]], lambda: ['make-string', n(), e('chr')], lambda: ['vector->string', ['string->vector', e('str')]], lambda: ['utf8->string', ['string->utf8', e('str')]],
                lambda: ['let', [['s', ['string-copy', e('str')]]], ['string-set!', 's', n(), e('chr')], 's'], lambda: ['let', [['s', ['string-copy', e('str')]]], ['string-copy!', 's', n(), e('str'), n()], 's'],
                lambda: ['let', [['s', ['make-string', '4', '#\\-']]], ['string-fill!', 's', e('chr'), n()], 's'], lambda: ['let', [['p', ['open-output-string']]], ['write-alike', e(self.pick(['str', 'sym', 'int'])), 'p'], ['display', e('str'), 'p'], ['get-output-string', 'p']],
                lambda: ['let', [['p', ['open-input-string', e('str')]]], ['let*', [['a', ['read-char', 'p']], ['b', ['read-line', 'p']]], ['list', ['eof-object?', 'a'], ['eof-object?', 'b'], ['if', ['string?', 'b'], 'b', '0']]]]],
            'lst': [
                lambda: ['append', e('lst'), e('lst')], lambda: ['reverse', e('lst')], lambda: ['list-tail', e('lst'), n()], lambda: ['cons', e(self.pick(['int', 'str', 'chr'])), e('lst')], lambda: ['vector->list', e('vec'), n()],
                lambda: ['map', self.pick(['+', 'list', 'cons', '*']), e('lst'), e('lst')], lambda: ['string->list', e('str')], lambda: ['or', ['memv', e('int'), e('lst')], "'()"], lambda: ['or', ['member', '2.0', "'(1 2 3)", '='], "'()"],
                lambda: ['or', ['assq', e('sym'), "'((a 1) (b))"], "'()"], lambda: ['or', ['assoc', e('int'), "'((1 one) (2 two))", self.pick(['=', '<'])], "'()"], lambda: ['list-copy', e('lst')], lambda: ['make-list', n(), e('chr')],
                lambda: ['call-with-values', ['lambda', [], ['apply', 'values', e('lst')]], 'list'], lambda: ['quasiquote', [['unquote', e('int')], ['unquote-splicing', e('lst')], ['unquote', e('sym')], 'c']],
                lambda: ['let', [['p', ['make-point', e('int'), e('str')]]], ['set-point-x!', 'p', ['list', ['point-y', 'p']]], ['list', 'p', ['point-x', 'p'], ['point?', 'p'], ['point?', e('vec')]]],
                lambda: ['let', [['l', ['list-copy', e('lst')]]], ['list-set!', 'l', n(), e('sym')], 'l'], lambda: ['point-x', self.pick([['make-point', "'(1)", '2'], e('vec')])]],
            'vec': [
                lambda: ['vector-append', e('vec'), e('vec')], lambda: ['vector-copy', e('vec'), n(), n()], lambda: ['list->vector', e('lst')], lambda: ['vector-map', self.pick(['+', 'list']), e('vec'), e('vec')],
                lambda: ['make-vector', n(), e('sym')], lambda: ['string->vector', e('str'), n()], lambda: ['let', [['v', ['vector', '1', '2', '3', '4']]], ['vector-copy!', 'v', n(), self.pick(['v', e('vec')]), n()], 'v'],
                lambda: ['let', [['v', ['vector', '1', '2', '3']]], ['vector-fill!', 'v', e('sym'), n()], 'v']],
            'chr': [lambda: ['string-ref', e('str'), n()], lambda: [self.pick(['char-upcase', 'char-downcase', 'char-foldcase']), e('chr')], lambda: ['integer->char', ['+', '1', ['char->integer', e('chr')]]]],
            'bytes': [
                lambda: ['bytevector-append', e('bytes'), e('bytes')], lambda: ['bytevector-copy', e('bytes'), n()], lambda: ['string->utf8', e('str')], lambda: ['make-bytevector', n(), '7'],
                lambda: ['let', [['b', ['bytevector', '1', '2', '3']]], ['bytevector-u8-set!', 'b', n(), self.pick(['0', '255', '256', '-1'])], 'b'], lambda: ['let', [['b', ['bytevector', '1', '2', '3']]], ['bytevector-copy!', 'b', n(), self.pick(['b', e('bytes')])], 'b']],
            'bool': [
                lambda: [self.pick(['string=?', 'string<?', 'string>=?', 'string-ci=?']), e('str'), e('str')], lambda: ['equal?', e('lst'), e('lst')], lambda: ['equal?', e('vec'), e('vec')], lambda: ['eqv?', e('int'), e('int')],
                lambda: [self.pick(['char<?', 'char=?', 'char-ci=?']), e('chr'), e('chr')], lambda: [self.pick(['char-alphabetic?', 'char-numeric?', 'char-whitespace?', 'char-upper-case?', 'char-lower-case?']), e('chr')],
                lambda: ['symbol=?', e('sym'), e('sym')], lambda: [self.pick(['list?', 'pair?', 'null?', 'vector?', 'string?', 'char?', 'symbol?', 'bytevector?', 'procedure?']), e(self.pick(['lst', 'vec', 'str', 'sym']))]],
            'int': [lambda: ['string-length', e('str')], lambda: ['length', e('lst')], lambda: ['vector-length', e('vec')], lambda: ['bytevector-u8-ref', e('bytes'), n()], lambda: ['char->integer', e('chr')], lambda: ['vector-ref', e('vec'), n()],
                    lambda: ['digit-value', e('chr')], lambda: ['apply', '+', e('int'), e('lst')], lambda: ['let', [['n', '0']], ['string-for-each', ['lambda', ['a', 'b'], ['set!', 'n', ['+', 'n', ['char->integer', 'a']]]], e('str'), e('str')], 'n']],
            'sym': [lambda: ['string->symbol', e('str')]],
        }[type])()


class ExactGenerator(R7RSGenerator):
    """Only numbers, and what is both R7RS and the core language with (exact-numbers)."""
    core = True

    def case(self):
        self.definitions, self.results = [], []
        self.numbers_part()
        return self.definitions + [['define', ['test@'], ['list'] + self.results]]
