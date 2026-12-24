"""Divide a program over several files, as modules (docs/MODULES.md).

The top-level forms of a case stay in order, but are cut into at most three
files, at places where nothing before refers to a definition after. So the
program means the same, and must give the same outcome.

Names are chosen to be confused: all modules call their variables v0, v1 ... so
that one name means different things in different files wherever no file needs
two of them. What is inlined from another module, or imported, must keep its
own meaning. A name in an outcome is translated back, for the comparison.
"""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
PARTS = 'abc'


def names(form):
    """The global variables of the program that a form mentions."""
    if isinstance(form, str):
        return {form} if '@' in form and form[0] not in '"#' else set()
    return set().union(*map(names, form)) if form else set()


def defined(form):
    if form[0] != 'define':
        return None
    return form[1] if isinstance(form[1], str) else form[1][0]


def assigned(form):
    if isinstance(form, str) or not form or form[0] == 'quote':
        return set()
    here = names(form[1]) if form[0] == 'set!' else set()
    return here.union(*map(assigned, form))


def cut(forms):
    """At most three lists of forms. (It depends on nothing else, for the reducer.)"""
    home = {defined(f): i for i, f in enumerate(forms) if defined(f)}
    places = [p for p in range(1, len(forms))
              if all(home.get(n, 0) < p for f in forms[:p] for n in names(f))]
    if not places:
        return [forms]
    chosen = sorted({places[len(places) // 3], places[2 * len(places) // 3]})
    return [forms[i:j] for i, j in zip([0] + chosen, chosen + [len(forms)])]


def rename(form, new):
    return new.get(form, form) if isinstance(form, str) else [rename(f, new) for f in form]


def show(form):
    return form if isinstance(form, str) else '(' + ' '.join(map(show, form)) + ')'


def split_case(number, forms):
    """[(module name, its text)], the last one exporting test<number>, and {full name: name
    in the program}."""
    parts = cut(forms)
    home = {defined(f): i for i, part in enumerate(parts) for f in part if defined(f)}
    used = [set().union(*map(names, part)) for part in parts]
    # A module that nobody uses does not run: use those that do more than define things.
    acts = [any(not defined(f) for f in part) for part in parts]
    for i in range(len(parts)):
        for j in range(i):
            exported = [n for n in home if home[n] == j and n in set().union(*used[j + 1:])]
            if acts[j] and exported and not used[i].intersection(exported):
                used[i].add(exported[0])
    short = {'test@': f'test{number}'}
    for name in [n for n in home if n != 'test@']:      # the first name that no file needs for another
        others = set().union(*(u for u in used if name in u))
        taken = {short.get(o) for o in others}
        short[name] = next(f'v{k}' for k in range(len(home)) if f'v{k}' not in taken)
    module = [f'c{number}{PARTS[i]}' for i in range(len(parts))]
    files = []
    for i, part in enumerate(parts):
        needed = {n: home[n] for n in used[i] if n in home and home[n] < i}
        later = set().union(*used[i + 1:])
        exported = [n for n in home if home[n] == i and (n in later or n == 'test@')]
        exports = lambda j: [n for n in home if home[n] == j and n in set().union(*used[j + 1:])]
        all_imported = [short[n] for j in range(i) for n in exports(j)]
        ambiguous = len(set(all_imported)) < len(all_imported)
        lines = ['(use "prelude.scm")']
        for j in range(i):
            wanted = sorted(short[n] for n in needed if needed[n] == j)
            by_name = ambiguous or (i + j + len(part)) % 2
            if wanted or not by_name or acts[j]:
                lines.append(f'(use "{module[j]}.scm"' + (' ' + ' '.join(wanted) if by_name else '') + ')')
        lines.append('(export' + ''.join(' ' + short[n] for n in exported) + ')')
        lines += [show(rename(f, short)) for f in part]
        # What another module assigns must be assigned here too.
        for n in sorted(set().union(*(assigned(f) for p in parts[i + 1:] for f in p))):
            if home.get(n) == i:
                lines.append(f'(set! {short[n]} {short[n]})')
        files.append((module[i], '\n'.join(lines) + '\n'))
    full = {f'{module[home[n]]}#{short[n]}': n.replace('@', f'.{number}') for n in home}
    return files, full


def write_modules(cases, directory):
    """Returns the main file, and the table of names."""
    os.makedirs(directory, exist_ok=True)
    def write(name, text):
        with open(f'{directory}/{name}.scm', 'w') as f:
            f.write(text)
        return f'{directory}/{name}.scm'
    with open(HERE + '/prelude.scm') as f:
        prelude = f.read()
    exports = re.findall(r'^\(define \(?([^\s()]+)', prelude, flags=re.M)
    for name, fields in re.findall(r'^\(define-record (\S+) ([^)]*)\)', prelude, flags=re.M):
        exports += [f'make-{name}', f'{name}?'] + [x for f in fields.split() for x in (f'{name}-{f}', f'set-{name}-{f}!')]
    write('prelude', '(export ' + ' '.join(exports) + ')\n' + prelude)
    uses, tests, table = [], [], {}
    for number, forms in cases:
        files, full = split_case(number, forms)
        for name, text in files:
            write(name, text)
        uses.append(f'(use "{files[-1][0]}.scm" test{number})\n')
        tests.append(f'(run-test {number} test{number})\n')
        table.update(full)
    return write('main', '(use "prelude.scm" run-test)\n' + ''.join(uses) + ''.join(tests)), table


def translate(outcome, table):
    return re.sub(r'c\d+[a-c]#\w+', lambda m: table.get(m.group(), m.group()), outcome)
