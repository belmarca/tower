"""Random macros, whose uses we also expand by hand.

`Macros` is a part of R7RSGenerator. A use gives two expressions, which must have
the same value: one with the macro, and its expansion, in which each variable has
a name of its own. In the one with the macro, names clash as much as they may:
the variables of the program are called like those that the macro binds, or like
`if`, `list`, `else`, and the literals it looks for. So this tests hygiene, and
needs no other Scheme that has it. Others only get the expansion.

While we work, the first character tells what a name is:
    ?e    a pattern variable
    ~t    a variable that a template binds
    ^u    a variable of the program that uses the macro
Expansion is by the report, except that it need not care for hygiene: all these
names are different.
"""
from generate import size

BOUND = ['t', 'x', 'tmp', 'loop', 'i', 'y']
CLASHES = BOUND * 2 + ['if', 'let', 'list', 'cons', '=>', 'else', 'lambda', 'begin', 'define', 'cond', 'quote', 'set!', 'car', 'cdr', 'or', '+', '<', '_', 'let*']


def matches(pattern, form, found):
    """Fill found: pattern variable -> form, or a list of them for one before `...`."""
    if isinstance(pattern, str):
        if pattern[0] == '?':
            found[pattern] = form
            return True
        return pattern == '_' or pattern == form
    if isinstance(form, str):
        return False
    if '...' not in pattern:
        return len(pattern) == len(form) and all(matches(p, f, found) for p, f in zip(pattern, form))
    at = pattern.index('...') - 1
    before, after = pattern[:at], pattern[at + 2:]
    end = len(form) - len(after)
    if end < at or not matches(before, form[:at], found) or not matches(after, form[end:], found):
        return False
    each = []
    for f in form[at:end]:
        each.append({})
        if not matches(pattern[at], f, each[-1]):
            return False
    for v in marked(pattern[at], '?'):
        found[v] = [e[v] for e in each]
    return True


def marked(form, mark):
    """The names in form that start with it, each once."""
    if isinstance(form, str):
        return [form] if form[0] == mark else []
    return list(dict.fromkeys(n for f in form for n in marked(f, mark)))


def fill(template, found):
    if isinstance(template, str):
        return found.get(template, template)
    result, i = [], 0
    while i < len(template):
        if template[i + 1:i + 2] == ['...']:
            repeated = [v for v in marked(template[i], '?') if isinstance(found[v], Repeated)]
            for k in range(len(found[repeated[0]])):
                result.append(fill(template[i], {**found, **{v: found[v][k] for v in repeated}}))
            i += 2
        else:
            result.append(fill(template[i], found))
            i += 1
    return result


class Repeated(list):
    """What a variable before `...` has matched, unlike a form."""


def repeat(found, pattern, depth=0):
    """Mark the lists in found that belong to `...`."""
    if isinstance(pattern, str):
        if pattern[0] == '?':
            wrap = lambda x, d: Repeated(wrap(y, d - 1) for y in x) if d else x
            found[pattern] = wrap(found[pattern], depth)
        return
    for i, p in enumerate(pattern):
        if p != '...':
            repeat(found, p, depth + (pattern[i + 1:i + 2] == ['...']))


def words(form):
    """All that a form mentions."""
    if isinstance(form, str):
        return {form, 'quote'} if form[0] == "'" else {form}
    return set().union(*map(words, form)) if form else set()


def renamed(form, names):
    return names.get(form, form) if isinstance(form, str) else [renamed(f, names) for f in form]


class Macros:
    def macros_part(self):
        self.macros = {}                        # name -> (how to use it, [(pattern, template)])
        self.arrows = set()                     # variables that should be called =>
        for _ in range(self.pick([1, 2, 3])):
            m = self.name('macro')
            self.macros[m] = self.new_macro(m, {})
            self.definitions.append(['cond-expand', ['tower', ['define-syntax', m, self.rules(m)]], ['else', ['begin']]])
        for _ in range(self.pick([1, 2, 3])):
            self.counter += 1
            for depth in (3, 3, 2, 2, 1):       # what macros use twice, inside of each other, grows fast
                use = self.use({}, depth)
                if size(self.by_hand(use)) < 400:
                    break
            self.results.append(['cond-expand', ['tower', ['same', str(self.counter), ['lambda', [], self.clashing(use, {})], ['lambda', [], self.by_hand(use)]]],
                                 ['else', ['same', str(self.counter), *[['lambda', [], self.by_hand(use)]] * 2]]])

    def rules(self, m, taken=()):
        """As syntax-rules. The variables bound by a template get common names, but not
        one that the template needs from outside."""
        def plain(rule):
            bound = marked(rule, '~')
            common = [n for n in BOUND if n not in taken]
            names = dict(zip(bound, self.rng.sample(common, min(len(common), len(bound)))))
            names |= {v: v[1:] for v in bound if v not in names} | {v: v[1:] for v in marked(rule, '?')}
            return renamed(list(rule), names)
        return ['syntax-rules', ['=>'], *map(plain, self.macros[m][1])]

    # ---- Definitions

    def new_macro(self, m, scope):
        """scope: variables around the definition, for a local macro."""
        self.counter += 1
        n = self.counter
        e, f, x, y, body = (f'?{v}{n}' for v in 'efxyb')
        t = lambda available, depth=2: self.template([*available, *scope], depth)
        some, loop = f'~s{n}', f'~l{n}'
        return self.pick([
            lambda: ('exprs 1', [(['_', e], t([e]))]),
            lambda: ('exprs 2', [(['_', e, f], t([e, f]))]),
            lambda: ('exprs *', [(['_', e, '...'], self.pick([['list', e, '...'], ['let', [[some, t([], 1)]], ['list', some, e, '...']],
                                                              ['list', ['let', [[some, e]], ['cons', some, t([some], 1)]], '...'], [['lambda', some, some], e, '...']]))]),
            lambda: ('exprs *', [(['_'], self.pick(["'()", "'end"])), (['_', e, f, '...'], self.pick([           # calls itself
                ['let', [[some, e]], ['cons', some, [m, f, '...']]], ['let', [[some, e]], ['if', some, ['list', some, [m, f, '...']], [m, f, '...']]],
                ['cons', e, ['let', [[some, t([], 1)]], ['cons', some, [m, f, '...']]]]]))]),
            *[lambda: ('arrow', [(['_', e, '=>', f], ['list', "'arrow", t([e, f])]), (['_', e, x, f], ['list', "'three", x, t([e, f, x])])])] * 2,
            lambda: ('names', [(['_', x, y], ['let', [[some, x]], ['set!', x, self.pick([y, t([y], 1)])], ['set!', y, some], t([x, y, some], 1)])]),
            lambda: ('bind', [(['_', x, e, body], self.pick([
                ['let', [[x, e]], body], ['let', [[some, t([e], 1)]], ['let', [[x, ['list', some, e]]], ['list', some, body]]],
                ['let', [[x, e]], ['let', [[some, body]], ['cons', some, t([some, x], 1)]]], ['let', [], ['define', some, e], ['define', x, ['list', some]], ['cons', some, body]],
                ['let', loop, [[x, e], [some, '0']], ['if', ['<', some, '2'], [loop, body, ['+', some, '1']], x]]]))]),
            lambda: ('bindings', [(['_', [[x, e], '...'], body], self.pick([
                ['let', [[x, e], '...'], body], [['lambda', [x, '...'], ['list', body, x, '...']], e, '...'], ['let', [[some, ['list', e, '...']]], ['let', [[x, e], '...'], ['cons', some, body]]]]))]),
            lambda: ('nested', [(['_', [e, f, '...'], '...'], self.pick([
                ['list', ['list', e, f, '...'], '...'], ['list', ['let', [[some, e]], ['list', f, '...', some]], '...'], ['list', ['list', e, '...'], ['list', f, '...'], '...'],
                ['list', f, '...', '...'] if self.chance(0) else ['list', ['cons', e, ['list', ['list', f], '...']], '...']]))]),
        ])()

    def template(self, available, depth):
        """An expression that uses these, and variables of its own."""
        if depth <= 0 or self.chance(.15):
            return self.pick(available) if available and self.chance(.8) else self.pick(["'c", '4', "'()", '#f'])
        t = lambda *more: self.template([*available, *more], depth - 1)
        a, b = f'~{self.local("a")}', f'~{self.local("b")}'
        others = [m for m, (kind, _) in self.macros.items() if kind.startswith('exprs')]
        return self.pick([
            lambda: ['list', t(), t()], lambda: ['if', t(), t(), t()], lambda: ['let', [[a, t()]], t(a)], lambda: ['let', [[a, t()], [b, t()]], ['list', a, t(a, b)]],
            lambda: ['let*', [[a, t()], [b, t(a)]], t(a, b)], lambda: [['lambda', [a], t(a)], t()], lambda: ['cond', [t(), t()], ['else', t()]], lambda: ['or', t(), t()],
            lambda: ['cond', [t(), '=>', ['lambda', [a], t(a)]], ['else', t()]], lambda: ['let', [], ['define', a, t()], t(a)], lambda: ['begin', ['note!', t()], t()],
            lambda: ['let', a, [[b, '0']], ['if', ['<', b, '2'], [a, ['+', b, '1']], t(b)]], lambda: ['let', [[a, t()]], ['set!', a, ['cons', a, t()]], a],
            lambda: self.macro_use(self.pick(others), lambda: t()) if others else ['list', t()]])()

    # ---- Uses

    def macro_use(self, m, expression):
        count = {'exprs 1': 1, 'exprs 2': 2, 'exprs *': self.pick([0, 1, 2, 3])}[self.macros[m][0]]
        return [m] + [expression() for _ in range(count)]

    def use(self, env, depth):
        """An expression with uses of macros. env: variables around it."""
        e = lambda *more: self.use([*env, *more], depth - 1)
        u, v = f'^{self.local("u")}', f'^{self.local("u")}'
        if depth <= 0 or self.chance(.1):
            return self.pick(list(env)) if env and self.chance(.75) else self.pick(["'k", '7', '"s"', '#f', "'(1 2)"])
        if self.chance(.35):
            return self.pick([lambda: ['let', [[u, e()]], e(u)], lambda: ['list', e(), e()], lambda: ['if', e(), e(), e()], lambda: ['begin', ['note!', e()], e()],
                              lambda: ['let', [[u, e()]], ['set!', u, ['list', u, e()]], e(u)], lambda: self.local_macro(env, depth)])()
        m = self.pick(list(self.macros))
        return self.used(m, env, depth)

    def used(self, m, env, depth):
        e = lambda *more: self.use([*env, *more], depth - 1)
        u, v = f'^{self.local("u")}', f'^{self.local("u")}'
        kind = self.macros[m][0]
        if kind.startswith('exprs'):
            return self.macro_use(m, e)
        if kind == 'arrow':
            if self.chance(.5):
                return [m, e(), '=>', e()]
            self.arrows.add(u)                  # then this is not the literal
            return ['let', [[u, e()]], [m, e(u), u, e(u)]]
        if kind == 'names':
            return ['let', [[u, e()], [v, e()]], ['list', [m, u, v], '1'] if self.chance(.3) else ['let', [[f'^{self.local("u")}', [m, u, v]]], ['list', u, v]]]
        if kind == 'bind':
            return [m, u, e(), e(u)]
        if kind == 'bindings':
            return [m, [[u, e()], [v, e()]][:self.pick([1, 2])], e(u)]
        return [m] + [[e() for _ in range(self.pick([1, 2, 3]))] for _ in range(self.pick([0, 1, 2]))]

    def local_macro(self, env, depth):
        """A macro that uses a variable around its definition, called where another one may hide it."""
        k, u, m = f'^{self.local("k")}', f'^{self.local("u")}', self.local('m')
        value, outside = self.use(env, 1), dict(self.macros)
        self.macros[m] = self.new_macro(m, [k])
        inner = ['let', [[u, self.use(env, 1)]], self.used(m, [*env, u], depth - 1)]
        form = ['let', [[k, value]], [self.pick(['let-syntax', 'letrec-syntax']) if m not in words(self.macros[m][1]) else 'letrec-syntax', [[m, None]], inner]]
        self.local_macros[m] = self.macros[m]
        self.macros = outside
        return form

    # ---- The two versions

    def by_hand(self, form):
        form = self.expand(form)
        return renamed(form, {n: n[1:] for n in marked(form, '~') + marked(form, '^')})

    def expand(self, form):
        if isinstance(form, str) or not form:
            return form
        known = {**self.macros, **self.local_macros}
        if isinstance(form[0], str) and form[0] in known:
            for pattern, template in known[form[0]][1]:
                found = {}
                if matches(pattern[1:], form[1:], found):
                    repeat(found, pattern[1:])
                    fresh = {v: '~' + self.local(v[1]) for v in marked(template, '~')}
                    return self.expand(fill(renamed(template, fresh), found))
            raise ValueError('no rule for ' + str(form))
        if form[0] in ('let-syntax', 'letrec-syntax'):
            return self.expand(form[2])
        return [self.expand(f) for f in form]

    def clashing(self, form, names):
        """The version with the macros. names: of the variables around it."""
        if isinstance(form, str):
            return names.get(form, form)
        if form and form[0] in ('let-syntax', 'letrec-syntax'):
            m = form[1][0][0]
            self.macros[m] = self.local_macros[m]
            rules = renamed(self.rules(m, names.values()), names)
            del self.macros[m]
            return [form[0], [[m, rules]], self.clashing(form[2], names)]
        # Variables that this form binds: the value of a let is outside of their scope, but this is simpler.
        here = [f for f in form if isinstance(f, str)] + [b[0] for f in form[1:2] if not isinstance(f, str) for b in f if b and not isinstance(b, str)]
        new = [v for v in here if isinstance(v, str) and v[0] == '^' and v not in names]
        if new:
            used = words(self.with_rules(form[1:]))
            taken = {names.get(w, w) for w in used}
            for v in new:
                free = [c for c in CLASHES if c not in taken]
                name = '=>' if v in self.arrows and '=>' in free else self.pick(free) if free and self.chance(.85) else v[1:]
                names = {**names, v: name}
                taken.add(name)
        return [self.clashing(f, names) for f in form]

    def with_rules(self, form):
        """The form with the rules of its local macros, whose words it uses, too."""
        if isinstance(form, str):
            return form
        if form and form[0] in ('let-syntax', 'letrec-syntax'):
            return [form[0], 'syntax-rules', [list(r) for r in self.local_macros[form[1][0][0]][1]], self.with_rules(form[2])]
        return [self.with_rules(f) for f in form]
