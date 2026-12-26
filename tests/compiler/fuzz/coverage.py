#!/usr/bin/env python3
"""Which constructs do programs written by people contain, but not the random ones?

    coverage.py [--count N] [--limit N] [--all] [text]

Compares the programs of the project with N random programs (default 400), using
constructs.scm, and lists by kind what never occurs in the random ones: how often
people write it, and in how many files. With --all, also what occurs there less than
a tenth as often. With a text, only what contains it.
"""
import argparse, collections, glob, os, subprocess, sys

from fuzz import HERE, ROOT, program
from generate import Generator
from limited import run, stop_all_on_signals
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

WRITTEN = ['examples/*.scm', 'bench/*.scm', 'src/main.scm', 'tests/lib/test-*.scm', 'tests/threads/*.scm',
           'tests/host/*.scm', 'tests/modules/*/main.scm', 'tests/compiler/*.scm', 'r7:tests/r7rs/[2-6]*.scm']


def constructs(prelude, files):
    """(how often, in how many files) for each construct."""
    totals, spread = collections.Counter(), collections.Counter()
    for f in files:
        status, out, err = run([f'{ROOT}/build/constructs', ROOT + '/lib/', prelude, f], 300, 1500, output=1 << 25)
        complaints = [l for l in err.decode('utf-8', 'replace').split('\n') if l and not l.startswith('warning: ')]
        if status != 0 or complaints:
            print(f'{f}: {status}', *complaints[:3], file=sys.stderr)
        for line in out.decode('utf-8', 'replace').splitlines():
            n, name = line.split('\t')
            totals[name] += int(n)
            spread[name] += 1
    return totals, spread


def main():
    p = argparse.ArgumentParser(usage=__doc__)
    p.add_argument('--count', type=int, default=400)
    p.add_argument('--limit', type=int, default=25)
    p.add_argument('--all', action='store_true')
    p.add_argument('text', nargs='?', default='')
    options = p.parse_args()
    stop_all_on_signals()
    os.chdir(ROOT)
    source, binary = HERE + '/constructs.scm', ROOT + '/build/constructs'
    newest = max(map(os.path.getmtime, [source] + glob.glob('src/*.scm') + glob.glob('lib/*.scm')))
    if not os.path.exists(binary) or os.path.getmtime(binary) < newest:
        subprocess.run(['bin/tower', source, '-o', binary], check=True, env={**os.environ, 'OPT': '-O1', 'JOBS': '3'})

    files = []
    for pattern in WRITTEN:
        r7 = 'r7:' if pattern.startswith('r7:') else ''
        files += [r7 + f for f in sorted(glob.glob(pattern[len(r7):]))]
    written, spread = constructs('-', files)
    os.makedirs('build/fuzz-compiler', exist_ok=True)
    batches = []
    for first in range(0, options.count, 50):
        batches.append(f'{ROOT}/build/fuzz-compiler/coverage-{first}.scm')
        with open(batches[-1], 'w') as f:
            f.write(program([(n, Generator(n).case()) for n in range(first, min(first + 50, options.count))]))
    random, _ = constructs(HERE + '/prelude.scm', batches)
    for b in batches:
        os.remove(b)

    share = sum(random.values()) / sum(written.values())
    kinds = collections.defaultdict(list)
    for name, n in written.items():
        if options.text in name and (name not in random or options.all and random[name] < n * share / 10):
            kinds[' '.join(name.split()[:2])].append((spread[name], n, name))
    for kind, missing in sorted(kinds.items()):
        total = sum(1 for name in written if name.startswith(kind + ' '))
        print(f'\n{kind}: {len(missing)} of {total}')
        for files_with, n, name in sorted(missing, reverse=True)[:options.limit]:
            print(f'{n:7} in {files_with:2} files  {name[len(kind) + 1:]}' + (f'   (random: {random[name]})' if name in random else ''))


if __name__ == '__main__':
    main()
