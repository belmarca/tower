#!/usr/bin/env python3
"""Differential fuzzer for the compiler: random programs, compiled and run by the seed.

    fuzz.py [--first N] [--count N] [--batch N] [--jobs N] [--modes plain,gc,asan]
            [--build DIR] [--no-reduce]
    fuzz.py --show N            print case N as a program
    fuzz.py --specialized ...   the same with the body of the test inside of (specialized ...);
                                --no-callcc: leave out programs that use call/cc, for then
                                the partial evaluator dares more

Case N always is the same program. As the C compiler is the slow part, a batch
of cases makes one program, in which each case prints "test N" and its outcome.
When outcomes differ, the case is reduced (parts are removed for as long as the
difference stays) and written to DIR/failure-N.scm.

Modes: plain is -O1; gc has tiny blocks, hence many collections, and checks the
whole heap around each one; asan has the sanitizers of GCC, also with tiny blocks.
In the REPL: module loads the definitions and compiles them with ,compile;
module-gc does it in a REPL that itself is compiled with the options of gc; eval
only loads them, so that the evaluator runs them. No C compiler: many more cases.
residual, with --specialized: the evaluator runs what the partial evaluator has left.
"""
import argparse, os, re, resource, subprocess, sys, threading
from concurrent.futures import ThreadPoolExecutor

from generate import Generator, size, text

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
MODES = {'plain': '', 'gc': '-DCHECK_HEAP -DBLOCK_BYTES=32768',
         'asan': '-g -fsanitize=address,undefined -DBLOCK_BYTES=32768'}
REPL_MODES = ('module', 'module-gc', 'eval')
TIMEOUT = 60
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


def limits(address_space):
    def set_limits():
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
        if address_space:
            resource.setrlimit(resource.RLIMIT_AS, (address_space, address_space))
    return set_limits


def outcomes(command, address_space=None, timeout=TIMEOUT, input=None, flags=''):
    """Run a program to its end, starting again after each case that kills it. {number: outcome}
    input: from the first case to run, what it reads."""
    results, start, slow = {}, 0, 0
    env = {**os.environ, 'CFLAGS': '-O1 ' + flags, 'ASAN_OPTIONS': 'detect_leaks=0:hard_rss_limit_mb=3000', 'UBSAN_OPTIONS': 'halt_on_error=1'}
    while True:
        try:
            r = subprocess.run(command + ([] if input else [str(start)]), input=input(start) if input else b'', stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               timeout=timeout, preexec_fn=limits(address_space), env=env)
            out, status, err = r.stdout, r.returncode, r.stderr
        except subprocess.TimeoutExpired as e:
            out, status, err = e.stdout or b'', 'timeout', e.stderr or b''
        ended = out.find(b'\nthe end\n')          # only in the REPL, which says more after it
        parts = re.split(rb'^test (\d+)\n', out if ended < 0 else out[:ended + 1], flags=re.M)
        for number, outcome in zip(parts[1::2], parts[2::2]):
            results[int(number)] = outcome.decode('utf-8', 'replace')
        if status == 0:
            return results
        if len(parts) < 3:                      # nothing ran: a problem of the whole program
            return {**results, 'broken': f'status {status}: ' + (err or out).decode('utf-8', 'replace')[-2000:]}
        last = int(parts[-2])
        results[last] = 'TIMEOUT' if status == 'timeout' else \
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
        env = {**os.environ, 'CFLAGS': MODES[mode], 'OPT': '-O1', 'JOBS': '1'}
        r = subprocess.run([ROOT + '/bin/tower', source, '-o', binary], env=env, timeout=900, preexec_fn=limits(None),
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        errors = [l for l in r.stdout.decode('utf-8', 'replace').split('\n') if not l.startswith('warning: ')]
        return None if r.returncode == 0 else '\n'.join(errors)[-2000:]

    def checked_system(self):
        """The compiler, with its REPL, compiled with the options of mode gc."""
        path, source = self.dir + '/tower-compiler-gc', ROOT + '/build/stage2.c'
        with self.lock:
            if not os.path.exists(path) or os.path.getmtime(path) < os.path.getmtime(ROOT + '/build/tower-compiler'):
                env = {**os.environ, 'CFLAGS': MODES['gc'], 'OPT': '-O1', 'JOBS': str(self.options.jobs), 'LDFLAGS': '-rdynamic'}
                subprocess.run([ROOT + '/bin/tower', source, '-o', path], env=env, check=True)
        return path

    def evaluator(self):
        """Specializes a program and evaluates the rest: tests/specialize/evaluate.scm."""
        path = self.dir + '/evaluate'
        sources = [ROOT + '/src/specialize.scm', ROOT + '/src/expand.scm', ROOT + '/src/optimize.scm', ROOT + '/tests/specialize/evaluate.scm']
        with self.lock:
            if not os.path.exists(path) or os.path.getmtime(path) < max(map(os.path.getmtime, sources)):
                env = {**os.environ, 'OPT': '-O1', 'JOBS': str(self.options.jobs)}
                subprocess.run([ROOT + '/bin/tower', sources[-1], '-o', path], env=env, check=True)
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
        got = outcomes([system, '--library', ROOT + '/lib/', '--repl'], None, timeout, input, flags)
        if 'broken' in got:
            raise ValueError(got['broken'])
        return got

    def differences(self, cases, name, mode, timeout=TIMEOUT):
        """[(number, seed's outcome, compiled outcome)], or raises ValueError if it does not compile."""
        path = f'{self.dir}/{name}'
        with open(path + '.scm', 'w') as f:
            f.write(program(cases))
        if mode not in REPL_MODES and mode != 'residual':
            problem = self.compile(path + '.scm', path, mode)
            if problem is not None:
                raise ValueError(problem)
        expected = outcomes([ROOT + '/build/seed', path + '.scm'], 4 << 30, timeout)
        if 'broken' in expected:
            raise ValueError('the seed: ' + expected['broken'])
        if mode in REPL_MODES:
            got = self.in_repl(cases, path, mode, 3 * timeout)
        elif mode == 'residual':
            got = outcomes([self.evaluator(), ROOT + '/lib/', path + '.scm'], None, 2 * timeout)
            if 'broken' in got:
                raise ValueError(got['broken'])
        else:
            got = outcomes([path], None, 2 * timeout)
        different, self.skipped = [], 0
        for number, _ in cases:
            a, b = expected.get(number), got.get(number, got.get('broken', 'MISSING'))
            if a is None or a == 'TIMEOUT' or 'out of memory' in a:
                continue                        # too big a program
            if a != b:
                different.append((number, a, b))
        for suffix in ['', '.c', '.scm', '-definitions.scm', '-run.scm']:
            if os.path.exists(path + suffix) and not different:
                os.remove(path + suffix)
        return different

    def batch(self, first, count, mode):
        cases = [(n, c) for n in range(first, first + count) if (c := case(n, self.options)) is not None]
        if not cases:
            return []
        name = f'batch-{first}-{mode}'
        try:
            return [(n, mode, a, b) for n, a, b in self.differences(cases, name, mode)]
        except ValueError as e:
            if count == 1:
                return [(first, mode, 'a program', 'DOES NOT COMPILE: ' + str(e))]
            half = count // 2
            return self.batch(first, half, mode) + self.batch(first + half, count - half, mode)
        except subprocess.TimeoutExpired:
            return [(first, mode, 'a program', 'COMPILATION TIMEOUT for the batch')]

    # ---- Reduction

    def reduce(self, number, mode, problem=None):
        """The smallest forms found that still give a difference (or, when compiling, the
        same problem). Each step tries many candidates at once, as cases of one program."""
        best = case(number, self.options)
        for step in range(60):
            candidates = sorted(smaller(best), key=size)
            seen, unique = set(), []
            for c in candidates:
                key = repr(c)
                if key not in seen:
                    seen.add(key)
                    unique.append(c)
            found = None
            for i in range(0, len(unique), 150):
                find = self.first_rejected if problem and mode not in REPL_MODES and mode != 'residual' else self.first_different
                found = find(unique[i:i + 150], f'reduce-{number}-{mode}', problem if find == self.first_rejected else mode)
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
        except (ValueError, subprocess.TimeoutExpired):     # some candidate does not compile
            if len(candidates) == 1:
                return None
            half = len(candidates) // 2
            return (self.first_different(candidates[:half], name, mode)
                    or self.first_different(candidates[half:], name, mode))

    def first_rejected(self, candidates, name, problem):
        for c in candidates:
            path = f'{self.dir}/{name}.scm'
            with open(path, 'w') as f:
                f.write(program([(0, c)]))
            r = subprocess.run([ROOT + '/bin/tower', '-c', path, '-o', path + '.c'], timeout=60, preexec_fn=limits(None),
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if r.returncode and kind_of_problem(r.stdout.decode('utf-8', 'replace')) == problem:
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
    p.add_argument('--batch', type=int, default=200)
    p.add_argument('--jobs', type=int, default=4)
    p.add_argument('--modes', default='plain,gc')
    p.add_argument('--build', default=ROOT + '/build/fuzz-compiler')
    p.add_argument('--no-reduce', action='store_true')
    p.add_argument('--show', type=int)
    p.add_argument('--specialized', action='store_true')
    p.add_argument('--no-callcc', action='store_true')
    options = p.parse_args()
    if options.show is not None:
        print(program([(options.show, case(options.show, options))]))
        return 0

    if options.no_callcc:                       # nor in what the programs use
        global HEADER
        with open(HERE + '/prelude.scm') as f:
            prelude = re.sub(r'\n;; A procedure that returns, one at a time.*?(?=\n;; ----)', '', f.read(), flags=re.S)
        HEADER = f'(include "{ROOT}/lib/all.scm")\n' + prelude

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
            forms = case(number, options) if options.no_reduce or 'TIMEOUT for the batch' in b else \
                fuzzer.reduce(number, mode, kind_of_problem(b) if 'NOT COMPILE' in b else None)
            path = f'{fuzzer.dir}/failure-{number}.scm'
            with open(path, 'w') as f:
                f.write(program([(number, forms)]))
            return path, forms, number
        for path, forms, number in pool.map(reduce, list(failures.items())[:12]):
            print(f'\n{path}:\n' + '\n'.join(text(form, number) for form in forms), flush=True)
    print(f'compiler fuzzer: cases {options.first} to {options.first + options.count - 1}, '
          f'modes {options.modes}: {len(failures)} differences')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
