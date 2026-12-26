#!/usr/bin/env python3
"""Interpreted, specialized, by hand in Tower, by hand in C: times and sizes.

    run.py [--rounds N] [--check] [name ...]

Each NAME.scm has a common part and three sections, each of which makes a program with
it; NAME.c is the same program in C. All must print the same. Times are the minimum of
the CPU time of N interleaved runs. Code is the size of the machine code (text segment)
less that of a program that only prints 1: that is the runtime and the common library.
"""
import argparse, os, re, resource, subprocess, sys
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
VARIANTS = ['interpreted', 'specialized', 'by hand', 'C']


def run(command, **options):
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    r = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=300, **options)
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    if r.returncode:
        sys.exit(f'{command}: status {r.returncode}\n' + (r.stderr + r.stdout).decode('utf-8', 'replace')[:3000])
    return r.stdout, after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime


def text_size(path):
    return int(subprocess.run(['size', path], stdout=subprocess.PIPE, check=True).stdout.split(b'\n')[1].split()[0])


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--rounds', type=int, default=5)
    p.add_argument('--check', action='store_true', help='only compare what the specialized ones print with what those in C do')
    p.add_argument('names', nargs='*')
    o = p.parse_args()
    names = o.names or ['regexp', 'brainfuck', 'vm', 'small', 'format', 'rec']
    build = ROOT + '/build/languages'
    os.makedirs(build, exist_ok=True)
    env = {**os.environ, 'JOBS': os.environ.get('JOBS', '2')}
    compiler = env.get('TOWER_COMPILER', ROOT + '/build/tower-compiler')
    programs, compile_times, sizes = {}, {}, {}
    for name in names:
        with open(f'{HERE}/{name}.scm') as f:
            common, *sections = re.split(r'^;;; .*\n', f.read(), flags=re.M)
        common = common.replace('(include "../', f'(include "{ROOT}/examples/languages/')
        for variant, section in zip(VARIANTS, sections):
            path = f'{build}/{name}-{variant.replace(" ", "-")}'
            with open(path + '.scm', 'w') as f:
                f.write(common + section)
            if o.check and variant != 'specialized':
                continue
            if o.check:                         # compile and run, without the library: much faster
                programs[name, variant] = [ROOT + '/bin/tower', 'run', path + '.scm']
                continue
            compile_times[name, variant] = min(
                run([compiler, path + '.scm', '--library', ROOT + '/lib/', '-o', path + '.c'])[1] for _ in range(2))
            run([ROOT + '/bin/tower', path + '.c', '-o', path], env=env)
            programs[name, variant] = [path]
            sizes[name, variant] = text_size(path)
        path = f'{build}/{name}-c'
        run(['gcc', '-O2', f'{HERE}/{name}.c', '-o', path])
        programs[name, 'C'] = [path]
        sizes[name, 'C'] = text_size(path)
    outputs = {k: run(command)[0] for k, command in programs.items()}
    wrong = [f'{n}: {v} prints something else than C' for n, v in outputs if outputs[n, v] != outputs[n, 'C']]
    if wrong:
        sys.exit('\n'.join(wrong))
    if o.check:
        print(f'languages: {len(outputs)} programs agree')
        return
    times = {k: [] for k in programs}
    for _ in range(o.rounds):
        for k, command in programs.items():
            times[k].append(run(command)[1])
    empty = f'{build}/empty'
    with open(empty + '.scm', 'w') as f:
        f.write('(print 1)\n')
    run([ROOT + '/bin/tower', '--whole', empty + '.scm', '-o', empty], env=env)
    print('Seconds, minimum of %d; in brackets KB of code more than a program that only prints 1.\n' % o.rounds)
    print('| | ' + ' | '.join(VARIANTS) + ' | specialized / by hand | compiler: interpreted, specialized |\n|---|' + '---:|' * 6)
    for name in names:
        t = {v: min(times[name, v]) for v in VARIANTS}
        cells = [f'{t[v]:.3f} ({(sizes[name, v] - text_size(empty)) / 1000:.0f})' if v != 'C' else f'{t[v]:.3f}' for v in VARIANTS]
        print(f'| {name} | ' + ' | '.join(cells) + f' | {t["specialized"] / t["by hand"]:.2f} | '
              + ', '.join(f'{compile_times[name, v]:.2f}' for v in VARIANTS[:2]) + ' |')


if __name__ == '__main__':
    main()
