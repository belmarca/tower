#!/usr/bin/env python3
"""Differential fuzzer for the compiler: random programs, compiled and run by the seed.

    fuzz.py [--first N] [--count N] [--batch N] [--jobs N] [--modes plain,gc,asan]
            [--build DIR] [--no-reduce] [--direct]
    fuzz.py --show N            print case N as a program
    fuzz.py --specialized ...   the same with the body of the test inside of (specialized ...);
                                --no-callcc: leave out programs that use call/cc, for then
                                the partial evaluator dares more

--direct: other programs, for direct functions, see direct.py.

Case N always is the same program. As the C compiler is the slow part, a batch
of cases makes one program, in which each case prints "test N" and its outcome.
When outcomes differ, the case is reduced (parts are removed for as long as the
difference stays) and written to DIR/failure-N.scm.

Modes: plain is -O1; gc is -O0, for speed, and has tiny blocks, hence many collections, and checks the
whole heap around each one; asan has the sanitizers of GCC, also with tiny blocks.
In the REPL: module loads the definitions and compiles them with ,compile;
module-gc does it in a REPL that itself is compiled with the options of gc; eval
only loads them, so that the evaluator runs them. No C compiler: many more cases.
residual, with --specialized: the evaluator runs what the partial evaluator has left.
Divided over several files, see modules.py: whole compiles them at once, separate
with tower -s and the options of gc, run with tower run.
"""
import argparse, os, re, shutil, sys, threading
from concurrent.futures import ThreadPoolExecutor

from direct import DirectGenerator
from generate import Generator, size, text
from limited import run, stop_all_on_signals
from modules import defined, names, translate, write_modules

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
MODES = {'plain': '', 'gc': '-DCHECK_HEAP -DBLOCK_BYTES=32768',
         'asan': '-g -fsanitize=address,undefined -DBLOCK_BYTES=32768'}
MODES |= {'whole': '', 'separate': MODES['gc'], 'run': ''}
FILE_MODES = ('whole', 'separate', 'run')
REPL_MODES = ('module', 'module-gc', 'eval')
TIMEOUT = 60
MEMORY, COMPILER_MEMORY = 400, 1500        # megabytes, for each process that we start, with its children
HEADER = f'(include "{ROOT}/lib/all.scm")\n(include "{HERE}/prelude.scm")\n'


def program(cases, run=True):
    """cases: pairs (number, forms)."""
    return HEADER + ''.join(
        '\n' + ''.join(text(form, number) + '\n' for form in forms)
        + (f'(run-test {number} test.{number})\n' if run else '')
        for number, forms in cases)


def case(number, options):
    """The forms of a case; None if it is not wanted."""
    forms = Generator(number).case()
    if options.no_callcc and re.search(r'call/cc|\(generator ', ' '.join(text(f, number) for f in forms)):
        return None
    if options.specialized:
        name, header, *body = forms[-1]
        forms[-1] = [name, header, ['specialized', ['let', [], *body]]]
    return forms


class Broken(Exception):
    """No outcome at all: the program does not compile, or it does not start."""


def outcomes(command, timeout=TIMEOUT, memory=MEMORY, input=None, flags=''):
    """Run a program to its end, starting again after each case that kills it, or that
    has to be stopped. {number: outcome}. input: from the first case to run, what it reads."""
    results, start, slow = {}, 0, 0
    env = {**os.environ, 'CFLAGS': '-O1 ' + flags, 'JOBS': '1', 'ASAN_OPTIONS': 'detect_leaks=0', 'UBSAN_OPTIONS': 'halt_on_error=1'}
    while True:
        status, out, err = run(command + ([] if input else [str(start)]), timeout, memory, input(start) if input else b'', env)
        ended = out.find(b'\nthe end\n')          # only in the REPL, which says more after it
        parts = re.split(rb'^test (\d+)\n', out if ended < 0 else out[:ended + 1], flags=re.M)
        for number, outcome in zip(parts[1::2], parts[2::2]):
            results[int(number)] = outcome.decode('utf-8', 'replace')
        if status == 0:
            return results
        if len(parts) < 3:                      # nothing ran: a problem of the whole program
            raise Broken(f'status {status}: ' + (err or out).decode('utf-8', 'replace')[-2000:])
        last = int(parts[-2])
        results[last] = 'STOPPED: ' + status if isinstance(status, str) else \
            f'DIED, status {status}: ' + err.decode('utf-8', 'replace')[:1500]
        start = last + 1
        slow += status == 'timeout'
        if slow > 3:
            return results


def kind_of_problem(message):
    """The first line of a message of the compiler, without names and numbers."""
    lines = [l for l in message.split('\n') if 'rror' in l] or [message]
    return re.sub(r'\S*\d\S*|\(proc .*|%main', '', lines[0][lines[0].index('rror') if 'rror' in lines[0] else 0:])


class Fuzzer:
    def __init__(self, options):
        self.options = options
        self.lock = threading.Lock()
        self.dir = os.path.abspath(options.build)
        os.makedirs(self.dir, exist_ok=True)

    def compile(self, source, binary, mode):
        env = {**os.environ, 'CFLAGS': MODES[mode], 'OPT': '-O1' if mode in ('plain', 'asan') else '-O0', 'JOBS': '1'}
        options = ['-s'] if mode == 'separate' else []
        status, out, err = run([ROOT + '/bin/tower', *options, source, '-o', binary], 900, COMPILER_MEMORY, env=env)
        errors = [l for l in (out + err).decode('utf-8', 'replace').split('\n') if not l.startswith('warning: ')]
        if isinstance(status, str):
            errors.append('error: compilation stopped: ' + status)
        return None if status == 0 else '\n'.join(errors)[-2000:]

    def checked_system(self):
        """The compiler, with its REPL, compiled with the options of mode gc."""
        path, source = self.dir + '/tower-compiler-gc', ROOT + '/build/stage2.c'
        with self.lock:
            if not os.path.exists(path) or os.path.getmtime(path) < os.path.getmtime(ROOT + '/build/tower-compiler'):
                env = {**os.environ, 'CFLAGS': MODES['gc'], 'OPT': '-O1', 'JOBS': str(self.options.jobs), 'LDFLAGS': '-rdynamic'}
                status, _, err = run([ROOT + '/bin/tower', source, '-o', path], 900, 2 * COMPILER_MEMORY, env=env)
                if status != 0:
                    raise Broken(f'the checked compiler: {status}: ' + err.decode('utf-8', 'replace')[-2000:])
        return path

    def evaluator(self):
        """Specializes a program and evaluates the rest: tests/specialize/evaluate.scm."""
        path = self.dir + '/evaluate'
        sources = [ROOT + '/src/specialize.scm', ROOT + '/src/expand.scm', ROOT + '/src/optimize.scm', ROOT + '/tests/specialize/evaluate.scm']
        with self.lock:
            if not os.path.exists(path) or os.path.getmtime(path) < max(map(os.path.getmtime, sources)):
                env = {**os.environ, 'OPT': '-O1', 'JOBS': str(self.options.jobs)}
                status, _, err = run([ROOT + '/bin/tower', sources[-1], '-o', path], 900, 2 * COMPILER_MEMORY, env=env)
                if status != 0:
                    raise SystemExit(f'the evaluator: {status}: ' + err.decode('utf-8', 'replace')[-2000:])
        return path

    def in_repl(self, cases, path, mode, timeout):
        """The outcomes of the cases when their definitions are loaded into the REPL."""
        with open(path + '-definitions.scm', 'w') as f:
            f.write(program(cases, run=False))
        def input(start):
            with open(path + '-run.scm', 'w') as f:
                f.write(f'(set! first-test {start})\n(newline)\n'
                        + ''.join(f'(run-test {n} test.{n})\n' for n, _ in cases) + '(display "the end\\n")\n')
            return (f',load "{path}-definitions.scm"\n' + (',compile\n' if mode != 'eval' else '')
                    + f',load "{path}-run.scm"\n').encode()
        system, flags = ROOT + '/build/tower-compiler', ''
        if mode == 'module-gc':
            system, flags = self.checked_system(), MODES['gc']
        return outcomes([system, '--library', ROOT + '/lib/', '--repl'], timeout, COMPILER_MEMORY, input, flags)

    def differences(self, cases, name, mode, timeout=None):
        """[(number, seed's outcome, compiled outcome)], or raises Broken."""
        path = f'{self.dir}/{name}'
        with open(path + '.scm', 'w') as f:
            f.write(program(cases))
        source, table = write_modules(cases, path + '-files') if mode in FILE_MODES else (path + '.scm', {})
        if mode not in REPL_MODES and mode not in ('run', 'residual'):
            problem = self.compile(source, path, mode)
            if problem is not None:
                raise Broken(problem)
        timeout = timeout or self.options.timeout
        expected = outcomes([ROOT + '/build/seed', path + '.scm'], timeout)
        if mode in REPL_MODES:
            got = self.in_repl(cases, path, mode, 3 * timeout)
        elif mode == 'run':                     # with compilation; -O0 wins over -O1
            got = outcomes([ROOT + '/bin/tower', 'run', source], 15 * timeout, COMPILER_MEMORY, flags='-O0')
        elif mode == 'residual':
            got = outcomes([self.evaluator(), ROOT + '/lib/', path + '.scm'], 2 * timeout)
        else:
            got = outcomes([path], 2 * timeout, 3 * MEMORY if mode == 'asan' else MEMORY)
        different, self.skipped = [], 0
        for number, _ in cases:
            a, b = expected.get(number), translate(got.get(number, 'MISSING'), table)
            if a is None or a.startswith('STOPPED') or 'out of memory' in a:
                continue                        # too big a program
            if a != b:
                different.append((number, a, b))
        for suffix in ['', '.c', '.scm', '-definitions.scm', '-run.scm']:
            if os.path.exists(path + suffix) and not different:
                os.remove(path + suffix)
        if not different:
            shutil.rmtree(path + '-files', ignore_errors=True)
        return different

    def batch(self, first, count, mode):
        cases = [(n, c) for n in range(first, first + count) if (c := case(n, self.options)) is not None]
        if not cases:
            return []
        name = f'batch-{first}-{mode}'
        try:
            return [(n, mode, a, b) for n, a, b in self.differences(cases, name, mode)]
        except Broken as e:
            if count == 1:
                return [(first, mode, 'a program', 'DOES NOT COMPILE: ' + str(e))]
            half = count // 2
            return self.batch(first, half, mode) + self.batch(first + half, count - half, mode)

    # ---- Reduction

    def reduce(self, number, mode, problem=None):
        """The smallest forms found that still give a difference (or, when compiling, the
        same problem). Each step tries many candidates at once, as cases of one program."""
        best = case(number, self.options)
        for step in range(60):
            candidates = sorted(smaller(best), key=size)
            if mode in FILE_MODES + ('residual',):    # an unbound variable would be called by another name
                candidates = [c for c in candidates if set().union(*map(names, c)) <= set(map(defined, c))]
            seen, unique = set(), []
            for c in candidates:
                key = repr(c)
                if key not in seen:
                    seen.add(key)
                    unique.append(c)
            found = None
            for i in range(0, len(unique), 150):
                find = self.first_rejected if problem and mode not in REPL_MODES + ('run', 'residual') else self.first_different
                found = find(unique[i:i + 150], f'reduce-{number}-{mode}', mode, *([problem] if find == self.first_rejected else []))
                if found:
                    break
            if not found:
                break
            best = found
        return best

    def first_different(self, candidates, name, mode):
        cases = list(enumerate(candidates))
        try:
            bad = {n for n, _, _ in self.differences(cases, name, mode, 10)}
            return next((c for n, c in cases if n in bad), None)
        except Broken:                          # some candidate does not compile
            if len(candidates) == 1:
                return None
            half = len(candidates) // 2
            return (self.first_different(candidates[:half], name, mode)
                    or self.first_different(candidates[half:], name, mode))

    def first_rejected(self, candidates, name, mode, problem):
        for c in candidates:
            path = f'{self.dir}/{name}.scm'
            with open(path, 'w') as f:
                f.write(program([(0, c)]))
            source = write_modules([(0, c)], path + '-files')[0] if mode in FILE_MODES else path
            only_c = ['-s'] if mode == 'separate' else ['-c']
            status, out, err = run([ROOT + '/bin/tower', *only_c, source, '-o', path + '.c'], 60, COMPILER_MEMORY, env={**os.environ, 'OPT': '-O0'})
            if status and kind_of_problem((out + err).decode('utf-8', 'replace')) == problem:
                return c


# ---- Smaller programs -----------------------------------------------------------------

def subexpressions(form):
    """Paths to the places in a form that hold expressions."""
    if isinstance(form, str) or not form:
        return []
    head = form[0]
    if head in ('quote', 'quasiquote'):
        return []
    if head == 'lambda':
        return [(i,) for i in range(2, len(form))]
    if head == 'define':
        return [(i,) for i in range(2, len(form))]
    if head == 'set!':
        return [(2,)]
    if head in ('let', 'let*', 'letrec', 'parameterize'):
        at = 2 if isinstance(form[1], str) else 1
        return [(at, i, 1) for i in range(len(form[at]))] + [(i,) for i in range(at + 1, len(form))]
    if head == 'cond':
        return [(i, j) for i in range(1, len(form)) for j in range(len(form[i])) if form[i][j] not in ('else', '=>')]
    if head in ('case', 'match'):
        return [(1,)] + [(i, j) for i in range(2, len(form)) for j in range(1, len(form[i]))
                         if not (isinstance(form[i][j], list) and form[i][j][:1] == ['when'] and j == 1)]
    return [(i,) for i in range(0 if isinstance(head, list) else 1, len(form))]


def get(form, path):
    for i in path:
        form = form[i]
    return form


def put(form, path, new):
    if not path:
        return new
    copy = list(form)
    copy[path[0]] = put(form[path[0]], path[1:], new)
    return copy


def all_paths(form):
    for p in subexpressions(form):
        yield p
        for q in all_paths(get(form, p)):
            yield p + q


def without_one(form):
    """The form with one of its parts deleted, where that leaves a valid form."""
    if isinstance(form, str) or not form or form[0] in ('quote', 'quasiquote'):
        return
    head = form[0]
    def drop(i):
        return form[:i] + form[i + 1:]
    if head in ('let', 'let*', 'letrec', 'parameterize'):
        at = 2 if isinstance(form[1], str) else 1
        if at == 1:
            for i in range(len(form[1])):
                yield put(form, (1,), form[1][:i] + form[1][i + 1:])
        else:                                   # a named let: the calls lose an argument too
            for i in range(len(form[2])):
                yield drop_argument(put(form, (2,), form[2][:i] + form[2][i + 1:]), form[1], i)
        first = at + 1
    elif head in ('lambda', 'define'):
        first = 2
    elif head == 'begin':
        first = 1
    elif head in ('cond', 'and', 'or', 'list', 'vector', 'string-append', '+', '*'):
        for i in range(1, len(form)):
            if len(form) > 2:
                yield drop(i)
        return
    elif head in ('case', 'match'):
        for i in range(2, len(form) - 1):
            yield drop(i)
        return
    else:
        return
    for i in range(first, len(form) - 1):
        yield drop(i)


def drop_argument(form, f, i):
    if isinstance(form, str) or form[:1] == ['quote']:
        return form
    form = [drop_argument(x, f, i) for x in form]
    return form[:i + 1] + form[i + 2:] if form[:1] == [f] and len(form) > i + 1 else form


def smaller(case):
    for i in range(len(case) - 1):              # a whole definition
        yield case[:i] + case[i + 1:]
    for i, form in enumerate(case):
        for path in [()] + list(all_paths(form)):
            here = get(form, path)
            for new in without_one(here):
                yield case[:i] + [put(form, path, new)] + case[i + 1:]
            if path and isinstance(here, list) and here:
                below = [get(here, p) for p in subexpressions(here)] if isinstance(here[0], str) and here[0] != 'define' else []
                for new in below + ['0', '#f', ['quote', []]]:
                    if size(new) < size(here):
                        yield case[:i] + [put(form, path, new)] + case[i + 1:]


# ---- Main ---------------------------------------------------------------------------------

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--first', type=int, default=0)
    p.add_argument('--count', type=int, default=400)
    p.add_argument('--timeout', type=int, default=TIMEOUT, help='for a batch run by the seed, in seconds')
    p.add_argument('--batch', type=int, default=50)
    p.add_argument('--jobs', type=int, default=3)
    p.add_argument('--modes', default='plain,gc')
    p.add_argument('--build', default=ROOT + '/build/fuzz-compiler')
    p.add_argument('--no-reduce', action='store_true')
    p.add_argument('--show', type=int)
    p.add_argument('--specialized', action='store_true')
    p.add_argument('--no-callcc', action='store_true')
    p.add_argument('--direct', action='store_true')
    options = p.parse_args()
    if options.direct:
        global Generator
        Generator = DirectGenerator
    if options.show is not None:
        print(program([(options.show, case(options.show, options))]))
        return 0

    if options.no_callcc:                       # nor in what the programs use
        global HEADER
        with open(HERE + '/prelude.scm') as f:
            prelude = re.sub(r'\n;; A procedure that returns, one at a time.*?(?=\n;; ----)', '', f.read(), flags=re.S)
        HEADER = f'(include "{ROOT}/lib/all.scm")\n' + prelude

    stop_all_on_signals()
    fuzzer = Fuzzer(options)
    work = [(first, min(options.batch, options.first + options.count - first), mode)
            for first in range(options.first, options.first + options.count, options.batch)
            for mode in options.modes.split(',')]
    failures = {}
    with ThreadPoolExecutor(options.jobs) as pool:
        for found in pool.map(lambda w: fuzzer.batch(*w), work):
            for number, mode, a, b in found:
                if number not in failures:
                    failures[number] = (mode, a, b)
                    print(f'case {number} ({mode})\n  seed:     {a[:300]!r}\n  compiled: {b[:300]!r}', flush=True)

        def reduce(item):
            number, (mode, a, b) = item
            forms = case(number, options) if options.no_reduce else \
                fuzzer.reduce(number, mode, kind_of_problem(b) if 'NOT COMPILE' in b else None)
            path = f'{fuzzer.dir}/failure-{number}.scm'
            with open(path, 'w') as f:
                f.write(program([(number, forms)]))
            if mode in FILE_MODES:
                write_modules([(number, forms)], f'{fuzzer.dir}/failure-{number}-files')
            return path, forms, number
        for path, forms, number in pool.map(reduce, list(failures.items())[:12]):
            print(f'\n{path}:\n' + '\n'.join(text(form, number) for form in forms), flush=True)
    print(f'compiler fuzzer: cases {options.first} to {options.first + options.count - 1}, '
          f'modes {options.modes}: {len(failures)} differences')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
