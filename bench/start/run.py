#!/usr/bin/env python3
"""How long does it take until a small program has run, and how much memory does it need?

    bench/start/run.py [--system S,S] [--runs N] [--only CASE,CASE] [--check]
        --system        of c, tower, tower-core, gambit, chez, python (those that are installed)
        --runs          of each case, by turns (15)
        --only          of program, cold, first, again, changed, repl
        --check         few runs of Tower, for `make check': do all cases work? (Whether what is kept is used: tests/modules/kept.sh)

The cases, for a program that prints a line:

    program     the executable
    cold        the same, when the system has nothing of it in memory: its own file is forgotten before each run, not the C library,
                which everybody uses
    first       from the source, never run before: `tower run', gsi, chez --script, python3
    again       the same once more
    changed     the same after a change of the program
    repl        the REPL reads the end of its input at once

For each: the median and the least time from start to end, the processor time, the peak memory. bench/run.py and bench/real/run.py show the
memory of programs that do something."""
import argparse, glob, os, shutil, statistics, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
BUILD = ROOT + '/build/start'            # on a disk, or nothing can be cold
R7RS = '(import (scheme base) (scheme write))\n(display "hello")\n(newline)\n'
PLAIN = '(display "hello")\n(newline)\n'
GAMBIT = os.path.dirname(os.environ.get('GSC', '/usr/local/Gambit/current/bin/gsc'))
CHEZ = os.environ.get('CHEZ', 'chez')
TOWER = ROOT + '/bin/tower'
C = '#include <stdio.h>\nint main(void) { puts("hello"); }\n'


def path(name):
    return f'{BUILD}/{name}'


def write(name, text):
    with open(path(name), 'w') as f:
        f.write(text)


def make(*command):
    subprocess.run(command, check=True, cwd=BUILD, stdout=subprocess.DEVNULL)


# system: (source, how to make an executable or None, how to run the source, the REPL)
SYSTEMS = {
    'c': (('c.c', C), lambda: make('gcc', '-O2', 'c.c', '-o', 'c'), None, None),
    'tower': (('tower.scm', R7RS), lambda: make(TOWER, 'tower.scm', '-o', 'tower'), [TOWER, 'run', path('tower.scm')], [TOWER, '--r7rs']),
    'tower-core': (('tower-core.scm', PLAIN), lambda: make(TOWER, '--core', 'tower-core.scm', '-o', 'tower-core'),
                   [TOWER, '--core', 'run', path('tower-core.scm')], [TOWER, '--core']),
    'gambit': (('gambit.scm', PLAIN), lambda: make(GAMBIT + '/gsc', '-exe', '-o', 'gambit', 'gambit.scm'), [GAMBIT + '/gsi', path('gambit.scm')], [GAMBIT + '/gsi']),
    'chez': (('chez.scm', PLAIN), None, [CHEZ, '--script', path('chez.scm')], [CHEZ, '-q']),
    'python': (('python.py', 'print("hello")\n'), None, ['python3', path('python.py')], ['python3', '-i']),
}
CASES = ['program', 'cold', 'first', 'again', 'changed', 'repl']


def measure(command, forget='-'):
    line = subprocess.run([path('measure'), '1', forget, *command], check=True, capture_output=True, text=True, cwd=BUILD).stdout.split()
    if line[4] != '0': sys.exit(f'{" ".join(command)}: status {line[4]}')
    return [int(line[0]) / 1e6, int(line[1]) / 1e6, int(line[2]) / 1024]


def one(system, case, n):
    (name, text), build, script, repl = SYSTEMS[system]
    if case in ('program', 'cold'):
        return build and measure([path(system)], path(system) if case == 'cold' else '-')
    if case == 'repl': return repl and measure(repl)
    if not script: return None
    if case == 'first':
        for f in glob.glob(path(f'.tower/{system}.run*')): (shutil.rmtree if os.path.isdir(f) else os.remove)(f)
    if case == 'changed':
        with open(path(name), 'w') as f: f.write(text.replace('hello', f'hello {n}'))
    return measure(script)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--system'), p.add_argument('--runs', type=int, default=15), p.add_argument('--only'), p.add_argument('--check', action='store_true')
    a = p.parse_args()
    there = {'gambit': os.path.exists(GAMBIT + '/gsc'), 'chez': shutil.which(CHEZ)}
    systems = a.system.split(',') if a.system else ['tower', 'tower-core'] if a.check else [s for s in SYSTEMS if there.get(s, True)]
    cases = a.only.split(',') if a.only else CASES
    runs = 2 if a.check else a.runs
    os.makedirs(BUILD, exist_ok=True)
    make('gcc', '-O2', '-static', HERE + '/measure.c', '-o', 'measure')
    for s in systems:
        write(*SYSTEMS[s][0])
        if SYSTEMS[s][1]: SYSTEMS[s][1]()
    results = {}
    for n in range(runs):                  # by turns; `again' comes after `first', which has made what is kept
        for case in cases:
            for s in systems:
                r = one(s, case, n)
                if r: results.setdefault((case, s), []).append(r)
    print('| case | system | median ms | least ms | CPU ms | peak MB |\n|---|---|--:|--:|--:|--:|')
    for case in cases:
        for s in systems:
            l = results.get((case, s))
            if l: print(f'| {case} | {s} | {statistics.median(r[0] for r in l):.1f} | {min(r[0] for r in l):.1f} | {min(r[1] for r in l):.1f} | {max(r[2] for r in l):.1f} |')


main()
