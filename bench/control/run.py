#!/usr/bin/env python3
"""Instructions for each kind of control flow in control.scm: early exits, continuations, handlers, dynamic state.

    bench/control/run.py [kind ...]
        --system S,S    of tower, generational (tower --gc=generational), gambit, chez, bigloo; default tower
        --check         only: do all systems give the same answers?
        --keep          leave what was built in build/control

One row for each kind: instructions for one of them, without the loop around it (`nothing'). They are counted step by step
(tools/count-instructions), 20 and 60 times the kind; what the first 20 need, which is once for all, does not count.
There is no garbage collection in so short a run, so what is allocated costs nothing here but the instructions that
allocate it. CHEZ and SCHEMEHEAPDIRS as Chez needs them, GSC is Gambit's compiler, BIGLOO Bigloo's.
"""
import argparse, os, re, shutil, subprocess, sys
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SUPPORT = ROOT + '/bench/real/support'
GSC = os.environ.get('GSC', '/usr/local/Gambit/current/bin/gsc')
CHEZ = os.environ.get('CHEZ', 'chez')
BIGLOO = os.environ.get('BIGLOO', 'bigloo')
COUNTER = ROOT + '/build/count-instructions'
IMPORT = r'^\(import .*\)$'


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read()


def build(system):
    """The command that runs the program with this system."""
    dir = f'{ROOT}/build/control/{system}'
    shutil.rmtree(dir, ignore_errors=True)
    os.makedirs(dir)
    source = read(HERE + '/control.scm')
    if system == 'gambit':
        source = (read(SUPPORT + '/gambit.scm') + '(define (flush-output-port) (force-output))\n(define call/cc call-with-current-continuation)\n'
                  + re.sub(IMPORT, '', source, flags=re.M))
        command, program = [GSC, '-exe', '-o', 'control', 'control.scm'], ['./control']
    elif system == 'chez':
        source = re.sub(IMPORT, '(import (scheme base) (scheme write) (only (chezscheme) command-line flush-output-port case-lambda))', source, flags=re.M)
        with open(dir + '/build.ss', 'w') as f:
            f.write('(optimize-level 2) (generate-wpo-files #t) (compile-imported-libraries #t)'
                    f'(library-directories (list (cons "{SUPPORT}/chez" "lib")))'
                    '(compile-program "control.scm" "control.so") (compile-whole-program "control.wpo" "control")')
        command, program = [CHEZ, '--script', 'build.ss'], [CHEZ, '--program', 'control']
    elif system == 'bigloo':
        source = '(module control (main start))\n' + re.sub(IMPORT, '', source, flags=re.M)
        command, program = [BIGLOO, '-O3', '-call/cc', '-o', 'control', 'control.scm'], ['./control']
    else:
        command, program = [ROOT + '/bin/tower', '--gc=' + ('generational' if system == 'generational' else 'copying'), '-o', 'control', 'control.scm'], ['./control']
    with open(dir + '/control.scm', 'w', encoding='utf-8') as f:
        f.write(source)
    p = subprocess.run(command, cwd=dir, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900)
    if p.returncode:
        sys.exit(f'{system}: not built\n' + p.stdout.decode('utf-8', 'replace')[-2000:])
    return dir, program


def run(place, arguments, counter=()):
    dir, program = place
    p = subprocess.run([*counter, shutil.which(program[0]) or program[0], *program[1:], *arguments], cwd=dir, stdin=subprocess.DEVNULL,
                       capture_output=True, timeout=600, env={**os.environ, 'TOWER_CORES': '1'})
    if p.returncode:
        sys.exit(f'{program} {arguments}: status {p.returncode}\n' + p.stderr.decode('utf-8', 'replace')[-2000:])
    return p


def instructions(place, kind):
    few, many = (int(run(place, [kind, str(n)], [COUNTER, '-m']).stderr.split()[-1]) for n in (20, 60))
    return (many - few) / 40


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('kinds', nargs='*')
    p.add_argument('--system', default='tower')
    p.add_argument('--check', action='store_true')
    p.add_argument('--keep', action='store_true')
    o = p.parse_args()
    systems = o.system.split(',')
    places = {s: build(s) for s in systems}
    kinds = o.kinds or run(places[systems[0]], []).stdout.decode().split()
    wrong = 0
    if o.check:
        expected = dict(line.split(' ', 1) for line in read(HERE + '/expected.txt').splitlines())
        for s in systems:
            for k in kinds:
                got = run(places[s], [k, '50']).stdout.decode().split('\n', 1)[1].strip()
                if got != expected[k]:
                    wrong += 1
                    print(f'{s}: {k}: {got}, not {expected[k]}')
    else:
        source = ROOT + '/tools/count-instructions.c'
        if not os.path.exists(COUNTER) or os.path.getmtime(COUNTER) < os.path.getmtime(source):
            subprocess.run(['gcc', '-O2', source, '-o', COUNTER], check=True)
        print('| |' + ''.join(f' {s} |' for s in systems) + '\n|---|' + '--:|' * len(systems))
        empty = {s: instructions(places[s], 'nothing') for s in systems}
        for k in kinds:
            if k != 'nothing':
                print(f'| {k} |' + ''.join(f' {instructions(places[s], k) - empty[s]:.0f} |' for s in systems), flush=True)
    if not o.keep:
        shutil.rmtree(ROOT + '/build/control', ignore_errors=True)
    sys.exit(1 if wrong else 0)


if __name__ == '__main__':
    main()
