#!/usr/bin/env python3
"""Random programs in which names clash: macros of the library, of modules and of the same file, and
definitions of the same names, in any order (docs/LANGUAGE.md, docs/MODULES.md).

    names.py [--tree DIR] [--first N] [--count N] [--jobs N] [--opt=-O0] [--build DIR] [--without library,later]
    names.py --show N       print program N, and the one with the names resolved

For each program we resolve all names by hand, in Python, and expand all macros: the result is a program
in one file, where each thing has a name of its own. The seed says what it prints. The program itself,
in 1 to 4 files, must print the same if it is compiled at once, separately and by `tower run'.

What we rely on, from the documentation:
  - at top level, a definition wins over a macro of that name from there on, and a define-macro over an
    earlier definition; what stands before has been expanded with the macro;
  - `use' does not take away what the file itself has defined before;
  - names in an expansion are looked up where the macro is used, except those that the macro's module
    exports, and those of its own that the user or the library has as well: they mean the module's;
  - the library's macros, and what macros of modules use of them, are not disturbed by definitions;
  - nor is what macros of modules, and the procedures that these call, do while they run.
"""
import argparse, copy, os, random, re, shutil, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from projects import ROOT, Tester, Wrong, run, stop_all_on_signals, write_files
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

# How to use what the library calls so; E is an expression. The other names must not occur in NAMES.
LIBRARY_MACROS = {
    'when': '(when #t E)', 'unless': '(unless #f E)', 'assert': '(begin (assert 1) E)', 'and': '(and 1 E)', 'or': '(or #f E)',
    'cond': '(cond (#f 1) (2 E))', 'case': '(case 2 ((1 2) E) ((3) 4))', 'let*': '(let* ((u E) (v u)) v)',
    'do': '(do ((i 0 (+ i 1))) ((= i 2) E))', 'match': '(match (cons 1 E) ((a . b) b))',
    'while': '(let ((i 0)) (while (< i 2) (set! i (+ i 1))) (vector i E))', 'let-values': '(let-values (((a b) (values 1 E))) b)',
    'parameterize': '(let ((p (make-parameter 1))) (parameterize ((p E)) (p)))', 'specialized': '(specialized E)'}
LIBRARY_PROCEDURES = {
    'not': '(not E)', 'reverse': "(reverse (cons E '()))", 'list': '(list E 1)', 'append': "(append (cons E '()) '())",
    'error': '(try (lambda () (error "m" E)) condition-irritants)', 'call-with-values': '(call-with-values (lambda () E) vector)'}
# What a macro can do while it runs, with the same names: each is E.
RUNNING = {
    'when': '(when #t E)', 'unless': '(unless #f E)', 'assert': '(begin (assert 1) E)', 'and': '(and 1 E)', 'or': '(or #f E)',
    'cond': '(cond (#f 1) (2 E))', 'case': '(case "b" (("a" "b") E) (else 4))', 'let*': '(let* ((u E) (v u)) v)',
    'do': '(do ((i 0 (+ i 1))) ((= i 2) E))', 'match': '(match (list 1 E) ((a b) b))',
    'while': '(let ((i 0)) (while (< i 2) (set! i (+ i 1))) E)', 'let-values': '(let-values (((a b) (values 1 E))) b)',
    'parameterize': '(let ((p (make-parameter 1))) (parameterize ((p E)) (p)))',
    'not': '(if (not #f) E 0)', 'reverse': "(car (reverse (cons E '())))", 'list': '(car (list E 1))', 'append': "(car (append (cons E '()) '()))",
    'error': '(try (lambda () (error "m" E)) (lambda (c) (car (condition-irritants c))))', 'call-with-values': '(call-with-values (lambda () E) (lambda (x) x))'}
RECORD = ['make-area', 'area?', 'area-x']           # what (define-record area x) defines
PLAIN = ['area', 'size', 'mix', *RECORD]
FILES = ['util', 'shapes', 'data']


class Skip(Exception):
    """Not a program that the documentation says something about."""


class Thing:
    """What a definition defines. kind: procedure, value, macro, make, test, get."""
    def __init__(self, number, kind, name, module, body=None):
        self.number, self.kind, self.name, self.module, self.body = number, kind, name, module, body
        self.flat = f'{kind}.{number}'
        self.running, self.helper = None, False         # for a macro: see RUNNING; does a procedure of the file do it?


# ---- Expressions: ('x',)  the parameter     ('k', n)  a constant     ('local', name, e)
#      ('name', name, e, library)       call it with e; library: the way that LIBRARY_... says
#      ('own', name, e)                 in a macro: ,(own-name name)
#      ('pass', name, e)                call it, but as the value of a variable

class Program:
    def __init__(self, number, without=()):
        self.rng, self.without = random.Random(number), without
        self.count = 0
        names = self.rng.sample(list(LIBRARY_MACROS), 3) + self.rng.sample(PLAIN[:3], 2) + self.rng.sample(RECORD, 1)
        if self.chance(.6) and 'library' not in without:
            names += self.rng.sample(list(LIBRARY_PROCEDURES), 1)
        self.names = names
        n = self.pick([0, 1, 1, 2, 2, 3])
        self.modules = [self.module(i, last=i == n, file='main' if i == n else FILES[i]) for i in range(n + 1)]
        self.clean()
        self.run_code(random.Random(-1 - number))

    def run_code(self, rng):
        """Let macros compute their expansions with what the library calls so: but not what their own file defines or
        imports, as a macro is compiled when it is first used."""
        for m in self.modules:
            known = {n for item in m['items'] if item[0] == 'use' for n in self.imported(item)} | set(self.owned(m))
            free = [n for n in RUNNING if n not in known and not (n == 'match' and 'list' in known)]
            for item in m['items']:
                if item[0] == 'define' and item[1].kind == 'macro' and free and rng.random() < .5:
                    clashing = [n for n in free if n in self.names]
                    item[1].running = rng.choice(clashing if clashing and rng.random() < .6 else free)
                    item[1].helper = rng.random() < .6

    def chance(self, p):
        return self.rng.random() < p

    def pick(self, l):
        return self.rng.choice(list(l))

    # ---- Making

    def module(self, i, last, file):
        """items: ('use', module, names or None), ('define', thing), ('record', things), ('probe', number, e)"""
        m = {'index': i, 'file': file, 'items': [], 'exports': [], 'last': last, 'part': None}
        uses = [j for j in range(i) if self.chance(.7)] or ([i - 1] if last and i else [])
        size = self.rng.randint(6, 12)
        places = sorted(self.pick([0, 0, 0, 1, 2, size // 2]) for _ in uses)
        variables = set()
        self.done = getattr(self, 'done', [])
        self.foreign = []                       # used more often, above all macros
        for j in uses:
            for n in self.done[j]['exports']:
                self.foreign += [n] * (3 if self.final(self.done[j], n).kind == 'macro' else 1)
        for k in range(size):
            while places and places[0] <= k:
                places.pop(0)
                m['items'].append(self.use(m, uses.pop(0)))
            r = self.rng.random()
            name = self.pick(self.names)
            if r < (.42 if last else .25):
                self.count += 1
                m['items'].append(('probe', self.count, self.expression(2)))
            elif r < (.68 if last else .7) or name in variables:
                self.count += 1
                m['items'].append(('define', Thing(self.count, 'macro', name, i, self.expression(self.pick([0, 1, 1, 2]), inside=name, macro=True))))
            elif name in RECORD:
                if variables & set(RECORD):
                    continue
                self.count += 1
                variables |= set(RECORD)
                m['items'].append(('record', [Thing(self.count, kind, n, i) for kind, n in zip(('make', 'test', 'get'), RECORD)]))
            else:
                self.count += 1
                variables.add(name)
                kind = self.pick(['procedure', 'procedure', 'procedure', 'value'])
                m['items'].append(('define', Thing(self.count, kind, name, i, self.expression(1, inside=name))))
        while uses:
            m['items'].append(self.use(m, uses.pop(0)))
        self.count += 1
        m['items'].append(('probe', self.count, self.expression(2)))
        macros = [self.final(self.done[item[1]], n) for item in m['items'] if item[0] == 'use' for n in self.imported(item)]
        mentioned = {t.body[1] for t in macros if t.kind == 'macro' and t.body[0] in ('name', 'own')} - variables - set(RECORD)
        if mentioned and self.chance(.6):       # at last, what the expansion of an imported macro mentions
            self.count += 1
            m['items'].append(('define', Thing(self.count, 'procedure', self.pick(sorted(mentioned)), i, ('x',))))
        if not last:
            m['exports'] = [n for n in self.owned(m) if self.chance(.7)]
        if self.chance(.2) and len(m['items']) > 4:
            a = self.rng.randint(1, len(m['items']) - 2)
            m['part'] = (a, self.rng.randint(a + 1, len(m['items'])))
        self.done.append(m)
        return m

    def owned(self, m, before=None):
        found = []
        for item in m['items'][:before]:
            for t in things(item):
                if t.name not in found:
                    found.append(t.name)
        return found

    def use(self, m, j):
        """What it imports must not come from two modules."""
        exports = self.done[j]['exports']
        before = {n for item in m['items'] if item[0] == 'use' for n in (self.done[item[1]]['exports'] if item[2] is None else item[2])}
        if not set(exports) & before and self.chance(.6):
            return 'use', j, None
        return 'use', j, [n for n in exports if n not in before and self.chance(.7)]

    def expression(self, depth, inside=None, macro=False):
        e = lambda: self.expression(depth - 1, inside, macro)
        if depth == 0:
            return ('x',) if self.chance(.6) else ('k', self.rng.randint(1, 9))
        name = self.pick(self.foreign if self.foreign and self.chance(.5) else self.names)
        if name == inside:
            return ('x',)
        if macro and self.chance(.25):
            return 'own', name, e()
        if not macro and self.chance(.1):
            return 'local', name, ('x',)
        if not macro and self.chance(.15):
            return 'pass', name, e()
        return 'name', name, e(), name in LIBRARY_MACROS and self.chance(.5) or name in LIBRARY_PROCEDURES and self.chance(.5)

    # ---- What does a name mean?

    def final(self, m, name):
        """The module's own thing of this name, for others; or None."""
        found = None
        for item in m['items']:
            for t in things(item):
                if t.name == name:
                    found = t
        return found

    def own(self, m, at, name):
        """The same before item number `at' of the module itself."""
        macro = None
        for item in m['items'][:at]:
            for t in things(item):
                if t.name == name:
                    macro = t if t.kind == 'macro' else None
        return macro or self.variable(m, name)

    def variable(self, m, name):
        for item in m['items']:
            for t in things(item):
                if t.name == name and t.kind != 'macro':
                    return t

    def look_up(self, m, at, name):
        """What the name means before item number `at' of the module: a Thing or 'library'."""
        macro, imported, owned = 'library' if name in LIBRARY_MACROS else None, None, False
        for i, item in enumerate(m['items']):
            if item[0] == 'use' and not owned and name in self.imported(item):
                t = self.final(self.done[item[1]], name)
                if i >= at and not self.variable(m, name) and t.kind != 'macro':
                    raise Skip                  # imported below: does it count already here?
                if i < at:
                    macro, imported = (t, None) if t.kind == 'macro' else (None, t)
            for t in things(item):
                if t.name == name:
                    owned = True
                    if i < at:
                        macro = t if t.kind == 'macro' else None
        found = macro or self.variable(m, name) or imported or (name in LIBRARY_PROCEDURES and 'library')
        if not found:
            raise Skip                          # unbound
        return found

    def imported(self, item):
        return self.done[item[1]]['exports'] if item[2] is None else item[2]

    def mentioned(self, macro, m, at, name, own):
        """The same for a name in the expansion of a macro that is used before item `at' of module m."""
        if macro.module == m['index']:
            found = self.own(m, at, name) if own and not m['last'] else self.look_up(m, at, name)     # own-name does nothing in the main program
        else:
            theirs = self.done[macro.module]
            found = self.final(theirs, name)
            if 'later' in self.without and not own and name in self.owned(m) and name not in self.owned(m, at):
                raise Skip
            if own:
                pass
            elif found:
                if name not in theirs['exports'] and name not in self.owned(m) and name not in LIBRARY_MACROS:
                    raise Skip                  # "which its module does not export"
            elif any(name in self.imported(i) for i in theirs['items'] if i[0] == 'use'):
                raise Skip                      # of a third module: nothing is promised
            elif name in LIBRARY_MACROS:
                found = 'library'
            elif name in LIBRARY_PROCEDURES and name not in self.owned(m):
                if any(name in self.imported(i) for i in m['items'] if i[0] == 'use'):
                    raise Skip
                found = 'library'
        if not found:
            raise Skip
        return found

    # ---- Resolving

    def resolve(self, e, m, at, x, depth=0):
        """(as written, resolved). x: the same for the parameter."""
        if depth > 12:
            raise Skip                          # macros that use each other
        if e[0] == 'x':
            return x
        if e[0] == 'k':
            return str(e[1]), str(e[1])
        if e[0] == 'local':
            a = self.resolve(e[2], m, at, x, depth)
            return f"(let (({e[1]} (lambda (y) (vector 'local y)))) ({e[1]} {a[0]}))", f"(vector 'local {a[1]})"
        a = self.resolve(e[2], m, at, x, depth)
        t = self.look_up(m, at, e[1])
        if e[0] == 'pass':
            if t == 'library' or t.kind not in ('procedure', 'test'):
                raise Skip
            return f'((car (cons {e[1]} 1)) {a[0]})', f'({t.flat} {a[1]})'
        if t == 'library':
            form = {**LIBRARY_MACROS, **LIBRARY_PROCEDURES}[e[1]]
            return form.replace('E', a[0]), form.replace('E', a[1])
        if t.kind == 'macro':
            return f'({e[1]} {a[0]})', self.expand(t, a[1], m, at, depth + 1)
        ways = {'procedure': '(N E)', 'test': '(N E)', 'value': '(vector N E)', 'make': f'(open.{t.number} (N E))', 'get': f'(vector (N one.{t.number}) E)'}
        way = ways[t.kind]
        there = '' if t.module == m['index'] else self.done[t.module]['file'] + '#'
        written = way.replace('(open.', f'({there}open.').replace(' one.', f' {there}one.')
        return written.replace('N', e[1]).replace('E', a[0]), way.replace('N', t.flat).replace('E', a[1])

    def expand(self, macro, x, m, at, depth=0):
        """The expansion of (macro x), resolved."""
        if depth > 12:
            raise Skip
        return f"(vector 'macro.{macro.number} {self.instance(macro.body, macro, x, m, at, depth)})"

    def instance(self, e, macro, x, m, at, depth):
        if e[0] in 'xk':
            return x if e[0] == 'x' else str(e[1])
        a = self.instance(e[2], macro, x, m, at, depth)
        t = self.mentioned(macro, m, at, e[1], e[0] == 'own')
        library = e[0] == 'name' and e[3]
        if (t == 'library') != bool(library):
            raise Skip                          # a template can only be written in one way
        if library:
            return {**LIBRARY_MACROS, **LIBRARY_PROCEDURES}[e[1]].replace('E', a)
        if t.kind == 'macro':
            return self.expand(t, a, m, at, depth + 1)
        if t.kind not in ('procedure', 'test'):
            raise Skip
        return f'({t.flat} {a})'

    def template(self, e):
        if e[0] == 'x':
            return ',x'
        if e[0] == 'k':
            return str(e[1])
        if e[0] == 'own':
            return f'(,(own-name {e[1]}) {self.template(e[2])})'
        if e[3]:
            return {**LIBRARY_MACROS, **LIBRARY_PROCEDURES}[e[1]].replace('E', self.template(e[2]))
        return f'({e[1]} {self.template(e[2])})'

    # ---- Leaving out what says nothing

    def clean(self):
        """Remove probes that raise Skip, and simplify bodies of procedures that do."""
        self.modules = self.done
        for m in self.modules:                  # give the probes some more chances
            for at, item in enumerate(m['items']):
                for _ in range(20 if item[0] == 'probe' else 0):
                    try:
                        self.resolve(m['items'][at][2], m, at, ('x', 'x'))
                        break
                    except Skip:
                        m['items'][at] = ('probe', item[1], self.expression(self.pick([1, 2, 2, 3])))
        self.simplify()

    def simplify(self):
        changed = True
        while changed:
            changed = False
            for m in self.modules:
                for at, item in enumerate(m['items']):
                    try:
                        if item[0] == 'probe':
                            self.resolve(item[2], m, at, ('x', 'x'))
                        elif item[0] == 'define' and item[1].kind != 'macro' and item[1].body:
                            self.resolve(item[1].body, m, at + 1, ('x', 'x') if item[1].kind == 'procedure' else ('1', '1'))
                    except Skip:
                        changed = True
                        if item[0] == 'define':
                            item[1].body = None
                        else:
                            m['items'][at] = ('nothing',)
            calls = {}                          # procedures that call each other never end
            for m in self.modules:
                for at, item in enumerate(m['items']):
                    if item[0] == 'define' and item[1].kind == 'procedure' and item[1].body:
                        calls[item[1]] = set(re.findall(r'procedure\.\d+', self.resolve(item[1].body, m, at + 1, ('x', 'x'))[1]))
            for t in calls:
                reached, new = set(), calls[t]
                while new:
                    reached |= new
                    new = {f for o in calls if o.flat in new and o.body for f in calls[o]} - reached
                if t.flat in reached and t.body:
                    t.body, changed = None, True

    # ---- Writing

    def files(self):
        result = {}
        for m in self.modules:
            lines = []
            for at, item in enumerate(m['items']):
                x = ('x', 'x')
                if item[0] == 'use':
                    names = '' if item[2] is None else ''.join(' ' + n for n in item[2] + ['nothing.' + str(item[1])])
                    lines.append(f"(use \"{self.modules[item[1]]['file']}.scm\"{names})")
                elif item[0] == 'define':
                    t = item[1]
                    if t.kind == 'macro':
                        quoted = f"(vector 'macro.{t.number} {self.template(t.body)})"
                        way, helper = RUNNING.get(t.running, 'E'), ''
                        if t.helper:
                            way, helper = f'(help.{t.number} E)', f"(define (help.{t.number} e) {way.replace('E', 'e')}) "
                        lines.append(f"{helper}(define-macro ({t.name} x) {way.replace('E', '`' + quoted)})")
                    elif t.kind == 'procedure':
                        body = self.resolve(t.body, m, at + 1, x)[0] if t.body else 'x'
                        lines.append(f"(define ({t.name} x) (vector 'procedure.{t.number} {body}))")
                    else:
                        lines.append(f"(define {t.name} 'value.{t.number})")
                elif item[0] == 'record':
                    n = item[1][0].number
                    lines.append(f"(define-record area x) (define (open.{n} r) (area-x r)) (define one.{n} (make-area 'one.{n}))")
                elif item[0] == 'probe':
                    lines.append(f'(define (probe.{item[1]} x) {self.resolve(item[2], m, at, x)[0]})')
                else:
                    lines.append('; nothing')
            if m['part']:
                a, b = m['part']
                result[m['file'] + '-part.scm'] = '\n'.join(lines[a:b]) + '\n'
                lines[a:b] = [f"(include \"{m['file']}-part.scm\")"]
            if m['last']:
                lines += [f'(display "{n}: ") (display (try (lambda () ({there}probe.{n} {n})) (lambda (c) (if (condition? c) (condition->string c) c)))) (newline)'
                          for there, n in self.probes()]
            else:
                helpers = [f'probe.{n}' for there, n in self.probes() if there == m['file'] + '#']
                helpers += [f'{w}.{t[0].number}' for kind, *t in m['items'] if kind == 'record' for t in t for w in ('open', 'one')]
                lines.insert(0, '(export ' + ' '.join([*m['exports'], f"nothing.{m['index']}", *helpers]) + f") (define nothing.{m['index']} 0)")
            result[m['file'] + '.scm'] = '\n'.join(lines) + '\n'
        return result

    def probes(self):
        return [('' if m['last'] else m['file'] + '#', item[1]) for m in self.used() for item in m['items'] if item[0] == 'probe']

    def used(self):
        """Modules that the main program needs."""
        found = []
        def visit(m):
            for item in m['items']:
                if item[0] == 'use':
                    visit(self.modules[item[1]])
            if m not in found:
                found.append(m)
        visit(self.modules[-1])
        return found

    def resolved(self, tree):
        lines = [f'(include "{tree}/lib/all.scm")']
        for m in self.used():
            for at, item in enumerate(m['items']):
                x = ('x', 'x')
                if item[0] == 'define' and item[1].kind == 'procedure':
                    t = item[1]
                    lines.append(f"(define ({t.flat} x) (vector 'procedure.{t.number} {self.resolve(t.body, m, at + 1, x)[1] if t.body else 'x'}))")
                elif item[0] == 'define' and item[1].kind == 'value':
                    lines.append(f"(define {item[1].flat} 'value.{item[1].number})")
                elif item[0] == 'record':
                    make, test, get = item[1]
                    n = make.number
                    lines.append(f"(define-record record.{n} x) (define {make.flat} make-record.{n}) (define {test.flat} record.{n}?) (define {get.flat} record.{n}-x)"
                                 f" (define (open.{n} r) ({get.flat} r)) (define one.{n} ({make.flat} 'one.{n}))")
                elif item[0] == 'probe':
                    lines.append(f'(define (probe.{item[1]} x) {self.resolve(item[2], m, at, x)[1]})')
        lines += [f'(display "{n}: ") (display (try (lambda () (probe.{n} {n})) (lambda (c) (if (condition? c) (condition->string c) c)))) (newline)' for _, n in self.probes()]
        return '\n'.join(lines) + '\n'

    # ---- Reducing

    def smaller(self):
        for m in range(len(self.modules)):
            for at in range(len(self.modules[m]['items'])):
                if self.modules[m]['items'][at][0] != 'nothing':
                    new = copy.deepcopy(self)       # done and modules are the same list there, too
                    new.modules[m]['items'][at] = ('nothing',)
                    for o in new.modules:       # exports and imports of what is gone
                        o['exports'] = [n for n in o['exports'] if new.final(o, n)]
                    for o in new.modules:
                        o['items'] = [('use', i[1], [n for n in i[2] if n in new.modules[i[1]]['exports']]) if i[0] == 'use' and i[2] is not None else i for i in o['items']]
                    try:
                        new.simplify()
                        yield new
                    except Skip:
                        pass


def things(item):
    return [item[1]] if item[0] == 'define' else item[1] if item[0] == 'record' else []


def check(tester, program, directory):
    shutil.rmtree(directory, ignore_errors=True)
    write_files(directory, program.files())
    with open(directory + '/resolved.scm', 'w') as f:
        f.write(program.resolved(tester.tree))
    expected = tester.outcome(run([tester.tree + '/build/seed', directory + '/resolved.scm'], 60, 300))
    if '\nstatus 0\n' not in expected:
        raise Wrong('our own mistake', expected)
    for how in 'run', 'at once', 'separately':
        if how == 'run':
            got = tester.outcome(tester.tower(directory, 'run', 'main.scm', seconds=120))
        else:
            built = tester.tower(directory, *(['-s'] if how == 'separately' else tester.whole), 'main.scm', '-o', 'program')
            got = tester.outcome(tester.program(directory)) if built[0] == 0 else 'does not build: ' + built[2].decode('utf-8', 'replace')[-800:]
        tester.count(how)
        if got != expected:
            old, new = expected.split('\n'), got.split('\n')
            lines = [f'- {a}\n+ {b}' for a, b in zip(old, new) if a != b][:4] if len(old) == len(new) else [got[:800]]
            raise Wrong(f'another result, {how}', '\n'.join(lines))


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--tree', default=ROOT)
    p.add_argument('--first', type=int, default=0)
    p.add_argument('--count', type=int, default=20)
    p.add_argument('--only', help='these numbers: 0,10')
    p.add_argument('--jobs', type=int, default=2)
    p.add_argument('--build', default=ROOT + '/build/names')
    p.add_argument('--opt', default='-O0')
    p.add_argument('--no-reduce', action='store_true')
    p.add_argument('--without', default='', help='''library: definitions with names of library procedures;
        later: names in expansions that the user defines after the use of the macro''')
    p.add_argument('--show', type=int)
    options = p.parse_args()
    if options.show is not None:
        program = Program(options.show, options.without.split(','))
        for path, text in program.files().items():
            print(f'--- {path}\n{text}')
        print('--- resolved\n' + program.resolved(ROOT))
        return 0
    stop_all_on_signals()
    tester, build = Tester(options), os.path.abspath(options.build)
    tester.whole = ['--whole'] if b'--whole' in run([options.tree + '/bin/tower', '--help'], 20, 300)[1] else []

    def test(number):
        program, directory = Program(number, options.without.split(',')), f'{build}/{number}'
        try:
            check(tester, program, directory)
            shutil.rmtree(directory, ignore_errors=True)
            return None
        except Wrong as w:
            wrong, progress = w, not options.no_reduce
        while progress:
            progress = False
            for candidate in program.smaller():
                try:
                    check(tester, candidate, directory)
                except Wrong as w:
                    if w.what == wrong.what:
                        program, wrong, progress = candidate, w, True
                        break
        check_again = f'{build}/failure-{number}'
        shutil.rmtree(check_again, ignore_errors=True)
        write_files(check_again, {**program.files(), 'resolved.scm': program.resolved(tester.tree)})
        return number, wrong, program
    failures = 0
    with ThreadPoolExecutor(options.jobs) as pool:
        numbers = [int(n) for n in options.only.split(',')] if options.only else range(options.first, options.first + options.count)
        for found in pool.map(test, numbers):
            if found:
                failures += 1
                number, wrong, program = found
                print(f'program {number}: {wrong.what}\n{wrong.details}', flush=True)
                if not options.no_reduce:
                    print(''.join(f'--- {path}\n' + ''.join(l + '\n' for l in text.split('\n') if l and l != '; nothing') for path, text in program.files().items()), flush=True)
    print(f'names {options.only or f"{options.first} to {options.first + options.count - 1}"}: {failures} wrong (' + ', '.join(f'{n} {what}' for what, n in tester.counts.items()) + ')')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
