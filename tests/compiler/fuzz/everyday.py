"""What people write, and `generate.py` alone would not: found by coverage.py.

Procedures that take continuations and call them from several places, that return
procedures, operators that are expressions, quoted data, the library. `Everyday` is
a part of the class Generator.
"""
OK, NO, DONE = ('ok', 2), ('no', 0), ('done', 1)


class Everyday:
    def everyday(self, type, env, size):
        """Any of these, its value noted; then an expression of the type."""
        r = self.fresh('e')
        value = self.weighted((4, lambda: self.with_continuations(env)), (3, lambda: self.returned_procedure(env)),
                              (2, lambda: self.odd_operator(env)), (6, lambda: self.library()), (1, self.named_variable), (4, self.small_form))
        if self.chance(.4):                     # in the position of the value itself
            return value if type == 'any' else ['begin', ['note!', value], self.expr(type, env, size // 2)]
        return ['let', [[r, value]], ['note!', r], self.expr(type, self.mark(env, r, 'any'), size // 2)]

    # ---- Continuations

    def deciding(self, continuations):
        """Parameters and body of a procedure that calls these from several places."""
        x, y = 'x', 'y'
        vars = {x: 'any', y: 'int'}

        def leaf():
            k, arity = self.pick(continuations)
            call = [k] + [self.tiny(self.pick(['any', 'int', 'any']), vars, self.pick([0, 0, 1])) for _ in range(arity)]
            return self.weighted((6, lambda: call), (1, lambda: ['cons', call, x]), (1, lambda: ['let', [['r', call]], ['list', 'r', y]]),
                                 (.6, lambda: ['begin', ['note!', y], call]), (.5, lambda: ['begin', call, y]),
                                 (.4, lambda: ['list'] + [k for k, _ in continuations]))

        def test():
            return self.pick([['pair?', x], ['fixnum?', x], ['string?', x], ['null?', x], ['<', y, '2'], ['=', y, '3'], ['eq?', x, "'a"], x,
                              ['and', ['fixnum?', x], ['<', x, y]], ['or', ['null?', x], ['=', y, '0']]])

        def tree(depth):
            if depth == 0:
                return leaf()
            return self.weighted(
                (4, lambda: ['if', test(), tree(depth - 1), tree(depth - 1)]), (1, lambda: ['cond', [test(), leaf()], [test(), leaf()], ['else', leaf()]]),
                (1.5, lambda: ['let', [['i', self.pick([['list-index', 'pair?', ['list', x, y]], ['and', ['string?', x], ['string-index', x, '#\\b']], test()])]],
                               ['if', 'i', leaf(), tree(depth - 1)]]),
                (.7, lambda: ['case', y, [['0', '1'], leaf()], [['2'], leaf()], ['else', leaf()]]))
        return [x, y] + [k for k, _ in continuations], tree(self.pick([1, 1, 1, 2]))

    def some_continuations(self):
        return self.rng.sample([OK, NO, DONE], self.pick([1, 1, 2, 2, 3]))

    def global_with_continuations(self):
        self.counter += 1
        name = f'cps{self.counter}@'
        continuations = self.some_continuations()
        params, body = self.deciding(continuations)
        self.with_ks.append((name, continuations))
        return ['define', [name] + params, body]

    def with_continuations(self, env):
        known = list(self.with_ks)
        local = None
        if not known or self.chance(.4):        # a local one: used once, it is inlined; more often, called or a label
            self.counter += 1
            name, continuations = f'decide{self.counter}', self.some_continuations()
            params, body = self.deciding(continuations)
            local = [name, ['lambda', params, body]]
            known.append((name, continuations))
        values = [v for v in ("x", "a", "b") if v in env] + ["'a", "'()", '3', '"abc"', "'(1 2)", '1.5']

        def call(depth, vars):
            name, continuations = known[-1] if local and self.chance(.7) else self.pick(known)
            arguments = [self.pick([['opaque', self.pick(values)], ['opaque', self.pick(values)], self.pick(values), self.tiny('any', vars, 1)]),
                         self.pick(['0', '1', '3', ['opaque', '2'], self.tiny('int', vars, 1)])]
            return [name] + arguments + [receiver(k, depth, vars) for k in continuations]

        def receiver(k, depth, outside):
            name, arity = k
            self.counter += 1
            params = [f'{p}{self.counter}' for p in ['a', 'b'][:arity]]
            vars = {**outside, **{p: 'any' for p in params}}
            if arity == 1 and self.chance(.15):
                return self.pick(['list', 'opaque', 'pair?', 'void?'])
            if depth and self.chance(.6):       # one inside of the other
                body = call(depth - 1, vars)
                if self.chance(.4):
                    body = self.pick([['cons', params[0] if params else '0', body], ['let', [['q', body]], ['list', 'q'] + params]])
            else:
                body = self.pick([['list', self.pick(list(vars) or ['0'])] + params, self.tiny('any', vars, 1), ['vector'] + params,
                                  ['begin', ['note!', self.tiny('any', vars, 0)], self.tiny('any', vars, 1)]])
            return ['lambda', params, body]
        use = call(self.pick([0, 1, 1, 2]), {})
        if self.chance(.3):
            use = ['list', use, call(0, {})]
        if self.chance(.25):                    # as in: a procedure for each of a list
            use = ['map', ['lambda', ['each'], call(self.pick([0, 1]), {'each': 'any'})], ['list', "'a", '2', '"b"']]
        return [self.pick(['let', 'letrec']), [local], use] if local else use

    # ---- Procedures that return procedures

    def layers(self, arities, vars):
        """The body that is left when some parameters have arrived."""
        if not arities:
            return self.pick([self.tiny('any', vars, 1), ['list'] + self.rng.sample(sorted(vars), min(2, len(vars))), self.tiny('num', vars, 2)])
        self.counter += 1
        n = arities[0]
        params = [f'{p}{self.counter}' for p in ['a', 'b', 'c'][:n]] if n != 'rest' else [f'l{self.counter}']
        inner = {**vars, **{p: 'any' for p in params}}
        rest = lambda: self.layers(arities[1:], inner)
        make = lambda: ['lambda', params[0] if n == 'rest' else params, rest()]
        state = f's{self.counter}'
        return self.weighted(
            (5, make), (1.5, lambda: ['if', self.tiny_test(vars, 0) if vars else '#t', make(), make()]),
            (1, lambda: ['let', [[state, self.tiny('int', vars, 1)]],
                         ['lambda', params[0] if n == 'rest' else params, ['set!', state, ['small', ['+', state, '1']]], ['list', state, rest()]]]),
            (.6, lambda: ['letrec', [[f'f{self.counter}', make()]], f'f{self.counter}']),
            (.6, lambda: ['begin', ['note!', "'made"], make()]))

    def global_returning(self):
        self.counter += 1
        name = f'make{self.counter}@'
        arities = [self.pick([1, 1, 2, 0]) for _ in range(self.pick([2, 2, 2, 3]))]
        if self.chance(.2):
            arities[-1] = 'rest'
        params = ['p', 'q', 'r'][:arities[0]]
        self.makers.append((name, arities))
        return ['define', [name] + params, self.layers(arities[1:], {p: 'any' for p in params})]

    def returned_procedure(self, env):
        if self.makers and self.chance(.7):
            f, arities = self.pick(self.makers)
        else:
            arities = [self.pick([1, 1, 2]), self.pick([0, 1, 1, 2, 'rest'])]
            f = self.layers(arities, {})
        arguments = lambda n: [self.pick(["'a", '1', '7', '2.5', "'(1 2)", ['opaque', '5']]) for _ in range(self.rng.randint(0, 3) if n == 'rest' else n)]
        for n in arities[:-1]:
            f = [f] + arguments(n)
        last = arities[-1]
        return self.weighted(
            (3, lambda: [f] + arguments(last)), (2, lambda: ['let', [['made', f]], ['list', ['made'] + arguments(last), ['made'] + arguments(last)]]),
            last in (1, 'rest') and (2, lambda: ['map', f, ['list', '1', "'b", '2.5']]),
            (1, lambda: ['apply', f, ['list'] + arguments(last)]), (1, lambda: ['let', [['made', ['opaque', f]]], ['made'] + arguments(last)]))

    def odd_operator(self, env):
        """The operator of a call is itself an expression."""
        self.counter += 1
        x = f'x{self.counter}'
        f = lambda: self.pick([['lambda', [x], self.tiny('any', {x: 'any'}, 1)], ['lambda', x, ['list', x, ['length', x]]], 'list', 'opaque', 'pair?'])
        data = self.pick(["'a", '3', '1.5', "'(1)"])
        flag = ['opaque', self.pick(['#t', '#f'])]
        operator = self.pick([
            ['if', flag, f(), f()], ['car', ['list', f(), f()]], ['vector-ref', ['vector', f(), f()], ['opaque', '1']],
            ['let', [['y', ['opaque', '2']]], ['begin', ['note!', 'y'], f()]], ['begin', ['note!', "'operator"], f()], ['cond', [flag, f()], ['else', f()]],
            ['let', [], f()], ['let', [], ['define', 'inner', f()], 'inner'], ['or', ['and', flag, f()], f()], ['cdr', ['cons', '1', f()]]])
        return [operator, data]

    # ---- The library, quoted data

    def numbers(self):
        return ["quote", [self.pick(['0', '1', '2', '3', '5', '-1', '10', '2.5']) for _ in range(self.rng.randint(1, 5))]]

    def library(self):
        """Calls that end, on data of their own: cyclic data would be the end of many procedures."""
        l, s = self.numbers, lambda: self.pick(['"hello world"', '"a,b,,c"', '"abc"', '""', '"key = value"', ['string-append', '"ab"', '"cab"']])
        c = lambda: self.pick(['#\\a', '#\\b', '#\\,', '#\\space', '#\\='])
        pairs = lambda: ['quote', [['a', '1'], ['b', '2', '3'], ['c']]]
        symbols = lambda: ['quote', self.pick([['a', 'b', 'c'], ['x'], [['a'], 'b', '"s"', '1.5'], []])]
        i = lambda: self.pick(['0', '1', '1', '2', ['opaque', '1'], '4'])
        self.counter += 1
        x = f'x{self.counter}'
        one = lambda t='any': ['lambda', [x], self.tiny(t, {x: 'num'}, 1)]
        ok = lambda: self.pick([['lambda', [x], ['<', x, self.pick(['2', '3'])]], 'fixnum?', ['lambda', [x], ['=', x, '1']], ['lambda', [x], self.tiny_test({x: 'num'}, 1)]])
        less = lambda: self.pick(['<', '>', ['lambda', ['a', 'b'], ['<', 'a', 'b']]])
        table = f't{self.counter}'
        return self.pick([
            lambda: ['list-ref', l(), i()], lambda: ['list-tail', l(), i()], lambda: ['list-head', l(), i()], lambda: ['last', l()],
            lambda: ['reverse', l()], lambda: ['append', l(), l()], lambda: ['append', l(), l(), symbols()], lambda: ['length', l()],
            lambda: ['iota', self.pick(['0', '3', '6'])], lambda: ['memq', "'b", symbols()], lambda: ['member', self.pick(["'(a)", '"s"', '1.5']), symbols()],
            lambda: ['assq', self.pick(["'a", "'b", "'z"]), pairs()], lambda: ['cadr', ['assq', self.pick(["'a", "'b"]), pairs()]],
            lambda: ['let', [['found', ['assq', self.pick(["'b", "'z"]), pairs()]]], ['if', 'found', ['cdr', 'found'], "'none"]],
            lambda: ['assoc', '"b"', ['list', ['cons', '"a"', '1'], ['cons', '"b"', l()]]],
            lambda: ['map', one(), l()], lambda: ['map', self.pick(['+', '-', '*', 'cons', 'list']), l(), l()], lambda: ['for-each', ['lambda', [x], ['note!', x]], l()],
            lambda: ['append-map', ['lambda', [x], ['list', x, x]], l()], lambda: ['filter', ok(), l()], lambda: ['find', ok(), l()],
            lambda: ['any', ok(), l()], lambda: ['every', ok(), l()], lambda: ['list-index', ok(), l()], lambda: ['delete', '1', l()],
            lambda: ['delete-duplicates', ['append', l(), l()]], lambda: ['sort', l(), less()],
            lambda: ['fold-left', self.pick(['+', ['lambda', ['acc', x], ['cons', x, 'acc']], 'max']), '0', l()],
            lambda: ['fold-right', self.pick(['cons', ['lambda', [x, 'acc'], ['if', ['<', x, '2'], 'acc', ['cons', x, 'acc']]]]), "'()", l()],
            lambda: ['vector-map', one(), ['list->vector', l()]], lambda: ['vector->list', ['vector-append', ['list->vector', l()], ['vector', '1']]],
            lambda: ['subvector', ['list->vector', l()], '0', i()], lambda: ['let', [['v', ['list->vector', l()]]], ['vector-sort!', 'v', less()], 'v'],
            lambda: ['string-append', s(), s(), '"!"'], lambda: ['substring', s(), i(), self.pick(['1', '3', '5'])], lambda: ['string-index', s(), c()],
            lambda: ['let*', [['s', s()], ['i', ['string-index', 's', c()]]], ['if', 'i', ['list', ['substring', 's', '0', 'i'], ['substring', 's', 'i', ['string-length', 's']]], ['list', 's']]],
            lambda: ['string-search', s(), self.pick(['"b"', '"world"', '""'])], lambda: ['string-split', s(), c()], lambda: ['string-join', ['string-split', s(), c()], '"-"'],
            lambda: ['string=?', s(), s()], lambda: ['string<?', s(), s()], lambda: ['string-prefix?', self.pick(['"a"', '"hello"']), s()],
            lambda: ['string->list', s()], lambda: ['list->string', ['map', 'char-upcase', ['string->list', s()]]], lambda: ['string-ref', s(), i()],
            lambda: ['string->symbol', s()], lambda: ['symbol->string', ['symbol-append', "'a", "'b"]], lambda: ['string->number', self.pick(['"12"', '"-1.5"', '"x"', '"#xff"', '"1e3"'])],
            lambda: ['number->string', self.pick(['10', '-255', '1.5', '1e100', ['/', '1', '3']])], lambda: ['equal?', l(), l()], lambda: ['equal?', symbols(), symbols()],
            lambda: [self.pick(['max', 'min', 'gcd', 'modulo', 'expt']), self.pick(['12', '7']), self.pick(['3', '8'])],
            lambda: [self.pick(['abs', 'floor', 'round', 'truncate', 'even?', 'zero?', 'exact->inexact']), self.pick(['3', '-4', ['opaque', '-7']])],
            lambda: [self.pick(['floor', 'round', 'sqrt', 'inexact->exact', 'exp']), self.pick(['2.', '-2.5', ['opaque', '6.25']])],
            lambda: ['with-output-to-string', ['lambda', [], ['write', self.pick([l(), symbols(), s()])], ['display', self.pick([l(), s()])]]],
            lambda: ['read-from-string', self.pick(['"(1 . 2)"', '"#(a b)"', '"\'x"', '"1.5"', '")"'])],
            lambda: ['let', [[table, ['make-table']]], ['for-each', ['lambda', [x], ['table-set!', table, x, ['+', x, '1']]], l()],
                     ['table-update!', table, '1', ['lambda', [x], ['list', x]], "'none"], ['list', ['table-ref', table, '1', '#f'], ['table-ref', table, '"no"', '#f'], ['table-count', table]]],
            lambda: ['condition-kind', ['try', ['lambda', [], ['car', l(), ]], ['lambda', ['c'], 'c']]],
            lambda: ['do', [['i', '0', ['+', 'i', '1']], [x, l(), ['cdr', x]]], [['null?', x], ['list', 'i', x]], ['note!', ['car', x]]],
            lambda: ['quasiquote', [['unquote', self.pick(['1', l()])], 'b', ['unquote-splicing', l()], ['c', ['unquote', ['+', '1', '2']]]]],
            lambda: ['let', [['x', self.pick(["'(add 1 2)", "'(neg 5)", "'(1 . 2)", "'()", "'#(1 2)"])]],
                     ['match', 'x', [["'add", 'a', 'b'], ['+', 'a', 'b']], [["'neg", 'a'], ['-', 'a']], [['a', '.', 'b'], ['cons', 'b', 'a']], ['_', "'other"]]],
        ])()

    def named_variable(self):
        """Global variables by their symbols, and other operations that are rare."""
        symbol = "'fuzz-variable"
        return self.pick([
            ['begin', ['set-symbol-value!', symbol, self.pick(['1', "'(a)", '2.5'])], ['list', ['symbol-value', symbol], ['symbol-bound?', symbol]]],
            ['symbol-value', ['opaque', "'no-such-variable"]], ['symbol-value', ['opaque', '5']], ['symbol-bound?', ['string->symbol', '"no-such-variable"']],
            ['eof-object?', ['eof-object']], ['let', [['x', ['opaque', self.pick(['1.5', '-0.', '1e300'])]]], ['make-flonum', ['flonum-high', 'x'], ['flonum-low', 'x']]],
            ['=', ['symbol-hash', "'ab"], ['symbol-hash', ['string->symbol', '"ab"']]], ['=', ['string-hash', '"ab"'], ['string-hash', ['string-append', '"a"', '"b"']]]])

    def small_form(self):
        """Each form in places where it seldom is, but may be."""
        self.counter += 1
        v, f, g = f'v{self.counter}', f'f{self.counter}', f'g{self.counter}'
        constant = lambda: self.pick(["'(1 2)", "'()", '"text"', '7', '#f', '#t', "'#(1 2)", '1.5'])
        flag = lambda: self.pick([['opaque', '#t'], ['opaque', '#f'], ['car', ['list', '#f']], ['vector-ref', ['vector', '#t', '1'], '0'], ['opaque', "'()"]])
        effect = lambda: self.pick([
            ['let', [['y', constant()]], ['set!', v, ['list', 'y', v]]], ['letrec', [['h', ['lambda', ['k'], ['if', ['<', '0', 'k'], ['begin', ['note!', 'k'], ['h', ['-', 'k', '1']]]]]]], ['h', '2']],
            ['if', flag(), ['set!', v, constant()]], ['if', flag(), ['note!', v], ['set!', v, "'else"]], ['vector-set!', ['vector', '1'], self.pick(['0', '1']), v],
            ['let', 'loop', [['k', '0']], ['if', ['<', 'k', '3'], ['begin', ['note!', 'k'], ['loop', ['+', 'k', '1']]]]]])
        return self.pick([
            lambda: ['let', [[v, constant()]], effect(), effect(), v],
            lambda: ['let', [[v, constant()], [f, ['lambda', [], constant()]]], ['let', [[g, ['lambda', [], effect()]]], [g], [g], ['list', v, [f]]]],
            lambda: ['let', [[v, ['vector', '1', '2']]], ['let', [[f, ['lambda', ['x'], ['vector-set!', v, '0', 'x']]]], [f, constant()], v]],
            lambda: ['let', [[v, ['vector', '#f', ['lambda', ['x'], ['list', 'x']]]]], ['vector-set!', v, '0', ['lambda', ['a', 'b'], ['cons', 'b', 'a']]],
                     ['list', [['vector-ref', v, '0'], '1', '2'], [['vector-ref', v, '1'], constant()]]],
            lambda: ['letrec', [[v, constant()], [f, ['lambda', ['x'], ['if', 'x', ['list', v, [f, '#f']], v]]], [g, self.pick(['0', "'()", '#t'])]], ['list', [f, '1'], g]],
            lambda: ['letrec', [[f, ['lambda', ['x', 'n'], ['cond', [['=', 'n', '0'], 'x'], [['pair?', 'x'], [f, ['cdr', 'x'], ['-', 'n', '1']]], ['else', [f, constant(), ['-', 'n', '1']]]]]]],
                     self.pick([[f, constant(), '4'], ['if', flag(), [f, "'(1)", '3'], [f, '1', '5']], ['list', [f, '1', '3'], [f, "'(a)", '2']]])],
            lambda: ['letrec', [[f, ['lambda', ['n', 'l'], ['if', ['<', 'n', '1'], ['list', "'even", 'l'], [g, ['-', 'n', '1'], ['cons', 'n', 'l']]]]],      # a state machine
                                [g, ['lambda', ['n', 'l'], ['if', ['<', 'n', '1'], ['list', "'odd", 'l'], [f, ['-', 'n', '1'], 'l']]]]], [self.pick([f, g]), self.pick(['3', '4']), "'()"]],
            lambda: ['attempt', ['lambda', [], [self.pick(['5', "'a", '"f"', '#f'])] + [constant()][:self.pick([0, 1])]]],
            lambda: ['if', constant(), "'yes", "'no"], lambda: ['if', flag(), constant(), constant()], lambda: ['not', flag()],
            lambda: [['lambda', ['f', 'g', 'x'], ['f', ['g', 'x'], ['g', ['f', 'x', '1']]]], 'list', 'opaque', constant()],
            lambda: [['lambda', ['a', 'b', 'c', 'd', 'e'], ['list', 'e', 'c', 'a']], '1', '2', '3', '4', constant()],
            lambda: [['lambda', ['a', '.', 'more'], ['list', 'a', 'more']]] + [constant() for _ in range(self.pick([1, 2, 4]))],
            lambda: ['let', [[f, ['lambda', ['a', 'b', '.', 'more'], ['list', 'more', 'b', 'a']]]], ['list', [f, '1', '2'], [f, '1', '2', '3', constant()]]],
            lambda: ['list', ['eq?', ['lambda', ['x'], 'x'], '5'], ['procedure?', ['lambda', ['x', 'y'], 'y']], ['pair?', ['lambda', 'x', 'x']]],
            lambda: [[['car', ['list', ['lambda', [], constant()]]]]][0], lambda: ['let', [], constant()], lambda: ['when', flag(), ['note!', '1'], constant()],
            lambda: ['let', [[v, constant()]], ['note!', ['begin', ['set!', v, constant()], v]], v],
        ])()

    # ---- Top level

    def top_level(self):
        """Definitions whose values are more than a constant, and forms that are not definitions."""
        self.counter += 1
        name = f'top{self.counter}@'
        x = self.pick(['3', '1.5', "'(1 2)", '"ab"'])
        value = self.pick([
            lambda: ['let', [['x', x]], ['list', 'x', self.tiny('any', {'x': 'any'}, 1)]], lambda: ['attempt', ['lambda', [], self.library()]],
            lambda: ['if', ['opaque', '#t'], x, "'()"], lambda: ['car', ['list', x]], lambda: ['let', [['count', '0']], ['lambda', [], ['set!', 'count', ['+', 'count', '1']], 'count']],
            lambda: ['letrec', [['f', ['lambda', ['n'], ['if', ['<', 'n', '1'], "'()", ['cons', 'n', ['f', ['-', 'n', '1']]]]]]], ['f', '3']], lambda: self.numbers()])()
        forms = [['define', name, value]]
        if self.chance(.5):
            forms.append(self.pick([
                ['set!', name, ['list', name, '1']], ['let', [['y', '1']], ['set!', name, ['cons', 'y', name]]], ['if', ['pair?', name], ['set!', name, ['cdr', name]]],
                ['for-each', ['lambda', ['y'], ['set!', name, ['cons', 'y', name]]], "'(1 2)"], ['begin', ['set!', name, ['vector', name]], ['vector-set!', name, '0', '5']]]))
        self.globals[name] = 'any'
        return forms
