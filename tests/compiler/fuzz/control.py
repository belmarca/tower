"""Random programs about control, `fuzz.py --control`: continuations that leave loops, go through other
procedures, are kept and called again, together with dynamic-wind, guard, handlers, parameters, deep recursion and threads.

    case = ControlGenerator(number).case()

What R7RSGenerator makes of control, and more of what the compiler and the runtime treat in ways of their own: a
continuation that is only called in the procedure that makes it (a jump, src/lower.scm), one that is only passed
down, one that is kept; tests of guard that do anything; stacks of several blocks.

A name of type `escape` in env takes one value, and may be called only while its call/cc is active; one of type
`many` any number of values; `kept@` is called again later, but not too often: see again.
"""
from r7rs import R7RSGenerator

# Without note!, as threads call them.
HELPERS = [
    '(define kept@ #f)',
    '(define (keep@ k) (set! kept@ k))',
    '(define (use@ k x) (k x))',
    "(define (through@ f) (let ((r (f))) (list 'through r)))",
    '(define (deep@ n f) (if (= n 0) (f) (let ((r (deep@ (- n 1) f))) (if (= n 7) (list n r) r))))',
    '(define (search@ good? l) (call/cc (lambda (return) (for-each (lambda (x) (if (good? x) (return x))) l) \'none)))',
    '(define (first-that@ good? l otherwise) (call/cc (lambda (return) (let loop ((l l)) (cond ((null? l) (otherwise)) ((good? (car l)) (return (car l))) (else (loop (cdr l))))))))',
]


class ControlGenerator(R7RSGenerator):
    def case(self):
        self.definitions, self.results, self.actors = list(HELPERS), [], []
        self.local_macros = {}
        self.thread = False                     # inside of one?
        self.control_part()
        return self.definitions + [['define', ['test@'], ['list'] + self.results]]

    def control(self, env, depth):
        if depth <= 0 or self.chance(.45):
            return super().control(env, depth)
        c = lambda more={}, less=1: self.control({**env, **more}, depth - less)
        atom = lambda more={}: self.atom({**env, **more})
        escapes = [v for v, t in env.items() if t == 'escape']
        many = [v for v, t in env.items() if t == 'many']

        def leave(k=None, more={}):
            """k gets a value, in one of many ways."""
            k = k or self.pick(escapes)
            a = lambda: atom(more)
            return self.pick([
                lambda: [k, a()], lambda: [k, a()], lambda: [k, ['begin', ['note!', "'leaving"], a()]], lambda: ['use@', k, a()], lambda: ['apply', k, ['list', a()]],
                lambda: ['through@', ['lambda', [], [k, a()]]], lambda: ['list', a(), [k, a()]], lambda: ['if', [k, a()], a(), a()], lambda: ['note!', [k, a()]],
                lambda: ['deep@', self.pick(['3', '40', '3000']), ['lambda', [], [k, a()]]], lambda: [k, self.control({**env, **more}, depth - 2)],
                lambda: ['for-each', ['lambda', ['y'], ['if', ['eq?', 'y', self.pick(["'b", "'z"])], [k, 'y']]], "'(a b c)"]])()

        def loop():
            """A loop that is left, or in which each turn can be."""
            k, i, l = self.local('k'), self.local('i'), self.local('loop')
            more = {k: 'escape', i: 'any'}
            stop = ['=', i, self.pick(['1', '2', '3', '4'])]
            if self.chance(.5):
                turn = ['begin', self.control({**env, **more}, depth - 2), [l, ['+', i, '1']]]
                return ['call/cc', ['lambda', [k], ['let', l, [[i, '0']], ['tick'], ['cond', [stop, self.pick([leave(k, more), atom(more)])], ['else', turn]]]]]
            acc = self.local('acc')
            turn = ['call/cc', ['lambda', [k], self.control({**env, **more, acc: 'any'}, depth - 2), self.pick([leave(k, more), atom(more)])]]
            return ['let', l, [[i, '0'], [acc, "'()"]], ['tick'], ['if', ['=', i, '3'], ['reverse', acc], [l, ['+', i, '1'], ['cons', turn, acc]]]]

        def nested():
            j, k = self.local('k'), self.local('k')
            more = {j: 'escape', k: 'escape'}
            inside = ['begin', ['if', self.pick([atom(), '#f']), leave(self.pick([j, k]), more)], c(more, 2)]
            between = self.pick([lambda x: x, lambda x: ['list', "'between", x], lambda x: ['let', [['x', x]], ['note!', 'x'], self.pick([[j, 'x'], 'x'])]])
            return ['call/cc', ['lambda', [j], between(['call/cc', ['lambda', [k], inside]])]]

        def local():
            """Local procedures that call k: jumps, or procedures of their own."""
            k, f, x = self.local('k'), self.local('f'), self.local('x')
            more = {k: 'escape', x: 'any'}
            use = self.pick([[f, atom()], ['list', [f, atom()], [f, atom()]], ['if', atom(), [f, "'one"], [f, "'other"]], ['through@', ['lambda', [], [f, atom()]]], ['begin', [f, atom()], c({k: 'escape'}, 2)]])
            return ['call/cc', ['lambda', [k], ['let', [], ['define', [f, x], ['tick'], self.pick([leave(k, more), ['if', x, leave(k, more), c(more, 2)]])], use]]]

        def assigned():
            k = self.local('k')
            return ['call/cc', ['lambda', [k], ['set!', k, ['let', [['old', k]], ['lambda', ['x'], ['old', ['list', "'wrapped", 'x']]]]], c({k: 'escape'})]]

        def several():
            k = self.local('m')
            return ['call-with-values', ['lambda', [], ['call/cc', ['lambda', [k], self.pick([leave_many(k), ['begin', c({k: 'many'}), leave_many(k)], c({k: 'many'})])]]], self.pick(['list', ['lambda', 'l', ['note!', 'l'], ['length', 'l']]])]

        def leave_many(k):
            return [k] + [atom() for _ in range(self.pick([0, 1, 2, 2, 3, 4, 6]))]

        def value():
            """The continuation itself is the value, or goes into some data."""
            k = self.local('k')
            return self.pick([
                lambda: ['let', [['r', ['call/cc', ['lambda', [k], k]]]], ['tick'], ['if', ['procedure?', 'r'], ['r', atom()], ['list', "'got", 'r']]],
                lambda: ['let', [['r', ['call/cc', ['lambda', [k], ['list', k, atom()]]]]], ['tick'], ['if', ['and', ['pair?', 'r'], ['procedure?', ['car', 'r']]], [['car', 'r'], atom()], ['list', "'got", 'r']]],
                lambda: ['call/cc', ['lambda', [k], ['let', [['v', ['vector', k, '1']]], [['vector-ref', 'v', ['opaque', '0']], atom()]]]]])()

        def kept():
            """Come back from anywhere, once or a few times."""
            k = self.local('k')
            if self.thread:
                return c()
            return self.pick([lambda: ['call/cc', ['lambda', [k], ['keep@', k], c({k: 'escape'})]],
                              lambda: ['let', [['k', 'kept@']], ['tick'], ['keep@', '#f'], ['if', 'k', ['k', atom()], c({}, 2)]]])()

        def deep():
            return ['deep@', self.pick(['1', '8', '100', '2000', '9000']), ['lambda', [], c()]]

        def wide():
            """A big frame."""
            names = [self.local('f') for _ in range(self.pick([4, 12, 40]))]
            return ['let*', [[n, self.pick([atom(), ['opaque', atom()]])] for n in names], ['let', [['r', c()]], ['list', 'r'] + names]]

        def search():
            x = self.local('x')
            good = ['lambda', [x], self.pick([['eq?', x, "'b"], ['note!', ['eq?', x, "'z"]], ['begin', c({x: 'any'}, 2), ['eq?', x, "'b"]]])]
            return self.pick([['search@', good, "'(a b c)"], ['first-that@', good, "'(a b c)", ['lambda', [], c({}, 2)]]])

        def threads():
            if self.thread:
                return c()
            safe, actors, self.actors, self.thread = {v: t for v, t in env.items() if t == 'any'}, self.actors, [], True
            bodies = [['lambda', ['note!', 'tick'], self.control(safe, depth - 1)] for _ in range(self.pick([1, 2, 3]))]
            self.actors, self.thread = actors, False
            return ['in-parallel'] + bodies

        def handled():
            """guard whose tests do something, and raise again through winds."""
            e, w = self.local('e'), self.local('w')
            test = self.pick([['begin', ['note!', "'test"], '#f'], ['begin', c({}, 2), '#f'], ['begin', c({}, 2), ['symbol?', e]], ['call/cc', ['lambda', ['t'], ['t', ['pair?', e]]]],
                              ['deep@', '50', ['lambda', [], ['begin', ['note!', "'deep-test"], ['number?', e]]]]])
            clauses = [[test, self.pick([['list', "'one", ['problem', e]], c({}, 2)])]]
            if self.chance(.3):
                clauses.append([['begin', ['note!', "'second"], '#t'], ['raise', self.pick(["'from-clause", ['list', "'again", ['problem', e]]])]])
            elif self.chance(.4):
                clauses.append([['memq', e, "'(a b)"], '=>', self.pick(['car', ['lambda', ['l'], ['note!', 'l'], 'l']])])
            body = self.pick([c(), self.raising(env), ['dynamic-wind', ['lambda', [], ['note!', f"'in{w}"]], ['lambda', [], self.pick([c({}, 2), self.raising(env)])], ['lambda', [], ['note!', f"'out{w}"]]],
                              ['through@', ['lambda', [], self.raising(env)]], ['deep@', '3000', ['lambda', [], self.raising(env)]]])
            return ['guard', [e] + clauses, body]

        def turns():
            """Two that take turns, each keeping its own continuation."""
            i, back, next = self.local('i'), self.local('back'), self.local('next')
            give = ['call/cc', ['lambda', ['here'], ['set!', next, 'here'], [back, i]]]
            body = ['for-each', ['lambda', [i], ['tick'], ['note!', ['list', "'given", give]]], "'(1 2 3)"]
            step = ['lambda', ['x'], ['call/cc', ['lambda', ['b'], ['set!', back, 'b'], ['if', next, [next, 'x'], ['begin', body, [back, "'end"]]]]]]
            return ['let', [[back, '#f'], [next, '#f']], ['let*', [['step', step], ['a', ['step', atom()]], ['b', ['step', atom()]], ['c', c({}, 2)], ['d', ['step', 'c']], ['e', ['step', "'last"]]], ['list', 'a', 'b', 'd', 'e']]]

        return self.weighted(
            (3, loop), (2, nested), (2, local), (.5, assigned), (1.2, several), (1, value), (1.5, kept), (1, deep), (.7, wide), (1.2, search),
            (.8, threads), (3, handled), (.7, turns), escapes and (2.5, leave), many and (2, lambda: leave_many(self.pick(many))))
