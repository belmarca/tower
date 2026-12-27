"""Random programs about places: record fields, parameters and globals that hold
fixnums, or flonums, always or almost always (see src/places.scm).

A case is one of generate.py with a record type of its own. Each field has a type
that all stores respect, but for those of one kind: setters, compare and swap,
allocation, arguments, calls of a procedure that is a value, or a procedure that does not know the type of the record. So if the compiler overlooks one kind of store, no
other store hides that. Stores also happen in handlers after an error.
"""
from generate import Generator


def without_computed_names(x):
    """A program that looks up a variable by a name that it computes can use all of them, so nothing is known about any place."""
    if not isinstance(x, list):
        return x
    if len(x) == 2 and x[0] == 'symbol-value' and isinstance(x[1], list) and x[1][0] == 'opaque':
        return x[1]
    return [without_computed_names(y) for y in x]


class RecordGenerator(Generator):
    def __init__(self, number):
        super().__init__(f'records {number}')
        self.fields = {f: self.pick(['flo', 'flo', 'int']) for f in 'abc'}      # those with flonums only become raw doubles
        # One store into a record of unknown type, anywhere in the program, and nothing is
        # known about fields any more: so not in all batches (of 200 cases). These have computed names, too.
        self.pokes = number // 200 % 4 == 3
        self.wrong = self.pick(['none', 'set', 'set', 'cas', 'make', 'call', 'escape'] + 5 * self.pokes * ['poke'])   # who may store another type
        if self.wrong == 'cas':
            self.fields['c'] = 'int'

    def value(self, kind, type, env, size):
        """Something to store in a place of the given type, by the given kind of store."""
        if kind == self.wrong and self.chance(.4):
            return self.expr(self.pick(['flo', 'sym', 'any']), env, size)
        x = self.expr(type, env, size)
        return ['bitwise-and', x, '1023'] if type == 'int' else x       # a fixnum for all to see

    def computed(self, f, env):
        """A new value for a field, from the fields."""
        x, y = ([f'body@-{self.pick([g for g, t in self.fields.items() if t == self.fields[f]])}', 'r@'] for _ in range(2))
        if self.fields[f] == 'int':
            return ['bitwise-and', self.pick([['+', x, y], ['-', x, '3'], ['down@', '3', x]]), '1023']
        return self.pick([[self.pick('+-*'), x, self.expr('flo', env, 3)], ['*', '.5', ['+', x, y]], ['mix@', x, y]])

    def store(self, env):
        f = self.pick('abc')
        i = str('abc'.index(f) + 1)
        v = lambda kind: self.computed(f, env) if self.chance(.4) else self.value(kind, self.fields[f], env, 5)
        # Flonums need not be eq? to themselves, so only fixnums are swapped successfully.
        old = ['body@-' + f, 'r@'] if self.fields[f] == 'int' and self.chance(.7) else self.pick(['#f', "'a", "'()", '1'])
        return self.weighted(
            (6, lambda: [f'set-body@-{f}!', 'r@', v('set')]),
            # Its type is tested, or else this would be like poke@.
            (8 if self.wrong == 'cas' else 2, lambda: ['let', [['r', 'r@'], ['new', v('cas')], ['old', old]],
                         ['if', ['body@?', 'r'], ['note!', ['%record-cas!', 'r', i, 'old', 'new']]]]),
            self.pokes and (2, lambda: ['poke@', 'r@', i, v('poke')]),
            (1, lambda: ['set!', 'r@', ['make-body@'] + [self.value('make', t, env, 4) for t in self.fields.values()]]),
            (1, lambda: ['note!', ['mix@', self.value('call', 'flo', env, 3), self.value('call', 'flo', env, 3)]]),
            (1, lambda: ['note!', ['down@', self.pick(['2', '5']), self.value('call', 'int', env, 3)]]),
            (.4, lambda: ['note!', ['map', 'half@', ['list', self.expr('num', env, 3), '3']]]),
            (.7, lambda: ['note!', [self.pick(['late@', 'half@', 'flsqrt']), ['body@-' + f, 'r@']]]),
            (2, lambda: ['try', ['lambda', [], self.store(env), self.trap(env), self.store(env)],
                         ['lambda', ['c'], self.store(env), self.store(env)]]))

    def any_case(self):
        out = super().any_case()
        test = out.pop()
        env = {}
        types = list(self.fields.values())
        late = self.pick(['flo', 'int', 'any'])
        stores = [self.store(env) for _ in range(self.rng.randint(2, 6))]
        if self.wrong == 'cas':                 # one that is sure to store something else
            stores.append(['let', [['r', 'r@'], ['old', ['body@-c', 'r@']]],
                           ['if', ['body@?', 'r'], ['note!', ['%record-cas!', 'r', '3', 'old', self.simple('any', env)]]]])
        if self.wrong == 'escape':              # arguments of a procedure that is used as a value
            stores.append(['note!', [['opaque', self.pick(['down@', 'mix@'])], '2', self.simple('any', env)]])
        definitions = [
            ['define-record', 'body@', 'a', 'b', 'c'],
            ['define', 'r@', ['make-body@'] + [self.simple(t, {}) for t in types]],
            ['define', 'scale@', self.pick(['1.5', '2', '.25'])],
            ['define', ['mix@', 'x', 'y'], ['+', ['*', 'x', 'scale@'], 'y']],
            ['define', ['down@', 'n', 'x'], ['if', ['<=', 'n', '0'], 'x', ['down@', ['-', 'n', '1'], ['small', ['+', 'x', 'n']]]]],
            ['define', ['half@', 'x'], ['*', 'x', '.5']],
            ['define', ['poke@', 'r', 'i', 'v'], ['%record-set!', 'r', 'i', 'v']],
            ['define', ['probe@', 'thunk'], ['note!', ['try', 'thunk', ['lambda', ['c'], ['condition-kind', 'c']]]]],
            ['define', ['late@', 'x'], ['+', 'x', 'global@']],          # may run before the next one
            ['define', ['run@', 'n'],
             ['if', ['>', 'n', '0'], ['begin', ['tick']] + stores +
              [['note!', ['list', ['body@-a', 'r@'], ['body@-b', 'r@'], ['body@-c', 'r@']]]] +
              [['probe@', ['lambda', [], ['+', ['body@-' + f, 'r@'], '1']]] for f in 'abc'] + [['run@', ['-', 'n', '1']]]]],
            ['define', 'early@', ['try', ['lambda', [], ['late@', '1']], ['lambda', ['c'], ['condition-kind', 'c']]]],
            ['define', 'global@', ['opaque', self.simple(late, {})]]]
        after = ['try', ['lambda', [], ['run@', self.pick(['1', '2', '5'])]], ['lambda', ['c'], ['note!', 'c']]]
        values = [[f'body@-{f}', 'r@'] for f in 'abc'] + ['early@', 'global@']
        forms = out + definitions + [test[:2] + [after] + test[2:-1] + [test[-1] + values]]
        return forms if self.pokes else without_computed_names(forms)


if __name__ == '__main__':
    import sys
    from generate import text
    for number in map(int, sys.argv[1:]):
        print('\n'.join(text(form, number) for form in RecordGenerator(number).case()))
