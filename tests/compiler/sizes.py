#!/usr/bin/env python3
"""The C for a long procedure must be proportional to its length: programs write such code, if not people.
Characters are counted, not seconds, so the result is always the same. And it must be right: a program with all
of these procedures, compiled, prints the same as with `tower run', which makes no C.

    sizes.py           with 250 and 500 forms of each kind
    sizes.py --table   sizes and CPU seconds for 125 to 1000

And ordinary programs must not become larger without anybody noticing: some sizes are compared with those in
sizes.expected, with 5% of room. If they are larger for a good reason:

    sizes.py --renew   write the sizes of today to that file; say why in the commit
"""
import os, resource, subprocess, sys, tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
COMPILER = os.environ.get('TOWER_COMPILER', ROOT + '/build/tower-compiler')
START = '(define m 0)\n(define (note k) (if (> k 1000000) (note (- k 1)) (set! m (+ m k))))\n'

# Forms in the body of a procedure of x.
FORMS = {
    'cond': '(cond ((= x {i}) (note 5)) ((> x 300) (note 7)) (else (note 1)))',
    'when': '(when (> x {i}) (note {i}))',
    'assert': '(assert (> 2000 (+ x {i}))) (set! m (+ m x))',
    'if': '(if (> x {i}) (set! m (+ m 1)) (set! m (- m x)))',            # calls nothing
    'let': '(let ((y (if (> x {i}) (note x) {i}))) (if (eq? y {i}) (note 3)))',
    'loop': '(do ((i 0 (+ i 1))) ((= i 2)) (when (> x i) (note {i})) (note 2))',
    'match': "(match (if (> x {i}) '(a 1) '(b)) (('a n) (note n)) (('b) (note 2)))"}


def procedure(kind, n):
    if kind == 'clauses':                   # one cond
        return '(define (clauses x)\n(cond ' + '\n'.join(f'((= x {i}) (note {i}) (note 1))' for i in range(n)) + '\n(else (note 9))))\n'
    if kind == 'quoted':
        return "(define (quoted x) (note (length '(" + ' '.join(f'({i} "s{i}" a{i % 50})' for i in range(20 * n)) + '))))\n'
    form, _, around = kind.partition(' ')
    start, end = AROUND[around]
    return (f'(define ({name_of(kind)} x)\n{start}' + '\n'.join(FORMS[form].replace('{i}', str(i)) for i in range(n)) + end + ')\n')


# The body of a loop; the same after a call, so that the loop does not start in the first C function; without calls, there, too.
AROUND = {
    '': ('', ''),
    'in-loop': ('(let loop ((j 0)) (when (< j 3)\n', '\n(loop (+ j 1))))'),
    'after-call': ('(note x) (let loop ((j 0)) (when (< j 3)\n', '\n(loop (+ j 1))))')}
KINDS = [*FORMS, 'cond in-loop', 'when in-loop', 'when after-call', 'if after-call', 'clauses', 'quoted']


def name_of(kind):
    return kind if kind in ('clauses', 'quoted') else 'long-' + kind.replace(' ', '-')


def call(kind):
    name = name_of(kind)
    return ''.join(f'({name} {x}) (print m)\n' for x in (0, 7, 400))


def compiled(text, directory):
    """Characters of C, CPU seconds."""
    with open(directory + '/long.scm', 'w') as f:
        f.write(text)
    before = resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime
    subprocess.run([COMPILER, directory + '/long.scm', '--library', ROOT + '/lib/', '-o', directory + '/long.c'], check=True, timeout=300)
    return os.path.getsize(directory + '/long.c'), resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime - before


EXPECTED = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sizes.expected')


def today(directory):
    result = {}
    for name, path in (('fib', 'bench/fib.scm'), ('markdown', 'examples/site/markdown.scm')):
        subprocess.run([COMPILER, path, '--library', 'lib/', '-o', directory + '/program.c'], check=True, timeout=300, cwd=ROOT)
        result[name + ', C with the library'] = os.path.getsize(directory + '/program.c')
    environment = {name: value for name, value in os.environ.items() if name not in ('OPT', 'CFLAGS')}
    subprocess.run([ROOT + '/bin/tower', ROOT + '/bench/fib.scm', '-o', directory + '/fib'], check=True, timeout=900, env=environment)
    result['fib, executable'] = os.path.getsize(directory + '/fib')
    return result


def compare(sizes):                      # the number of those that are too large
    with open(EXPECTED) as f:
        expected = {name: int(size) for name, size in (line.rsplit(': ', 1) for line in f)}
    too_large = 0
    for name, size in sizes.items():
        if size > 1.05 * expected[name]:
            too_large += 1
            print(f'{name}: {size} bytes, more than 5% above {expected[name]}. If there is a good reason: tests/compiler/sizes.py --renew')
        elif size < 0.95 * expected[name]:
            print(f'{name}: only {size} bytes instead of {expected[name]}. Keep it that way: tests/compiler/sizes.py --renew')
    return too_large


def main():
    failures = 0
    with tempfile.TemporaryDirectory() as directory:
        if sys.argv[1:] == ['--renew']:
            with open(EXPECTED, 'w') as f:
                f.writelines(f'{name}: {size}\n' for name, size in today(directory).items())
            return 0
        nothing = compiled(START + '(print m)', directory)[0]
        sizes = lambda kind, numbers: [compiled(START + procedure(kind, n) + call(kind), directory) for n in numbers]
        if sys.argv[1:] == ['--table']:
            for kind in KINDS:
                print(f'{kind:16}' + ''.join(f'{(size - nothing) / 1000:9.0f} KB {seconds:5.2f} s' for size, seconds in sizes(kind, (125, 250, 500, 1000))), flush=True)
            return 0
        failures += compare(today(directory))
        for kind in KINDS:
            small, large = [size - nothing for size, _ in sizes(kind, (250, 500))]
            if large > 2.3 * small:
                failures += 1
                print(f'{kind}: {small} characters of C for 250, but {large} for 500')
        with open(directory + '/long.scm', 'w') as f:
            f.write(START + ''.join(procedure(kind, 60) for kind in KINDS) + ''.join(call(kind) for kind in KINDS))
        subprocess.run([ROOT + '/bin/tower', '--whole', directory + '/long.scm', '-o', directory + '/long'], check=True, timeout=600)
        got, expected = [subprocess.run(command, capture_output=True, text=True, timeout=300)
                         for command in ([directory + '/long'], [ROOT + '/bin/tower', 'run', directory + '/long.scm'])]
        if got.returncode or not got.stdout or (got.stdout, got.returncode) != (expected.stdout, expected.returncode):
            failures += 1
            print(f'compiled, it prints\n{got.stdout[-500:]}{got.stderr[-500:]}and with tower run\n{expected.stdout[-500:]}{expected.stderr[-500:]}')
    print(f'sizes: {failures} FAILED' if failures else 'sizes: in proportion')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
