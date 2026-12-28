#!/usr/bin/env python3
"""Compare the two garbage collectors (docs/GENERATIONS.md): time, pauses, memory.

    bench/collectors.py [options] program.scm [argument ...]     compile it for both, and run
    bench/collectors.py [options] --kept DIRECTORY ...           run what these have left, compiled for both:
        CFLAGS=-DTIME_PAUSES bench/real/run.py --system tower,generational --keep              in build/real
        CFLAGS=-DTIME_PAUSES tools/r7rs-benchmarks DIR --full --system tower,generational --keep DIRECTORY
    --runs N      by turns (3); shown is the run with the least processor time
    --cores N     TOWER_CORES (1)
    --limit MB    TOWER_MEMORY; each program that needs more fails
    --least S     not the programs that take less than this with the first collector (0)

One row for each program, `copying -> generational`: processor time of all; that of the collector; how often; how much was copied; the median
of the pauses, the longest one, and for the generational one the median of the collections of everything and their number; the largest memory
of the process. Pauses are in processor time of the collecting thread, so with --cores 1 it does not matter that others use the machine.
"""
import argparse, os, re, statistics, subprocess, sys, tempfile

os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SYSTEMS = ('tower', 'generational')


def run(command, dir, o):
    env = {**os.environ, 'TOWER_STATS': '1', 'TOWER_CORES': str(o.cores), **({'TOWER_MEMORY': str(o.limit)} if o.limit else {})}
    input = open(dir + '/input') if os.path.exists(dir + '/input') else subprocess.DEVNULL
    with tempfile.TemporaryFile() as errors, tempfile.TemporaryFile() as output:
        # /usr/bin/time: the memory of Python, which starts it, does not count
        p = subprocess.Popen(['/usr/bin/time', '-q', '-f', 'peak %M'] + command, cwd=dir, env=env, stdin=input, stdout=output, stderr=errors)
        _, status, usage = os.wait4(p.pid, 0)
        p.returncode = 0
        errors.seek(0)
        text = errors.read().decode('utf-8', 'replace')
        output.seek(0)
        printed = output.read(1 << 20)
    count = re.search(r'^collections: (\d+), .* copied (\d+) MB', text, re.M)
    if status or not count:
        return {'failed': f'status {os.waitstatus_to_exitcode(status)}: ' + (re.sub(r'(?m)^pause .*\n', '', text).strip() or 'no statistics')[:300]}
    pauses = [(k, float(ms)) for k, ms in re.findall(r'^pause (\w) ([\d.]+) ms$', text, re.M)]
    if len(pauses) != int(count[1]):
        return {'failed': 'compiled without -DTIME_PAUSES'}
    return {'time': usage.ru_utime + usage.ru_stime, 'pauses': pauses, 'copied': int(count[2]), 'printed': printed,
            'memory': int(re.search(r'^peak (\d+)', text, re.M)[1]) / 1024}


def show(name, best):
    a, b = (best[s] for s in SYSTEMS)
    ms = lambda r: [t for _, t in r['pauses']] or [0]
    all = [t for k, t in b['pauses'] if k == 'e']
    pair = lambda f, form: f'{f(a):{form}} → {f(b):{form}}'
    print(f'| {name} | {pair(lambda r: r["time"], ".2f")} | {pair(lambda r: sum(ms(r)) / 1000, ".2f")} | {pair(lambda r: len(r["pauses"]), "d")} '
          f'| {pair(lambda r: r["copied"], "d")} | {pair(lambda r: statistics.median(ms(r)), ".1f")} | {pair(lambda r: max(ms(r)), ".1f")} '
          f'| {statistics.median(all or [0]):.1f}, {len(all)} | {pair(lambda r: r["memory"], ".0f")} |', flush=True)


def compare(name, commands, o):
    best = {}
    for i in range(o.runs):
        for s in SYSTEMS:
            r = run(*commands[s], o)
            if 'failed' in r:
                print(f'| {name} | {s}: {r["failed"]} |', flush=True)
                return None
            if s not in best or r['time'] < best[s]['time']:
                best[s] = r
        if i == 0 and best[SYSTEMS[0]]['time'] < o.least:
            return None
    show(name, best)
    return best


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--runs', type=int, default=3)
    p.add_argument('--cores', type=int, default=1)
    p.add_argument('--limit', type=int)
    p.add_argument('--least', type=float, default=0)
    p.add_argument('--kept', action='store_true')
    p.add_argument('names', nargs=argparse.REMAINDER)
    o = p.parse_args()
    if not o.names:
        p.error('which program?')
    print('| program | time, s | collector, s | collections | copied, MB | median pause, ms | longest pause, ms | of everything: median, number | memory, MB |')
    print('|---|--:|--:|--:|--:|--:|--:|--:|--:|')
    results = []
    if o.kept:
        for dir in map(os.path.abspath, o.names):
            for name in sorted(d[len('tower-'):] for d in os.listdir(dir) if d.startswith('tower-') and not d.startswith('tower-whole-')):
                at = {s: f'{dir}/{s}-{name}' for s in SYSTEMS}
                if all(os.access(f'{d}/{name}', os.X_OK) for d in at.values()):
                    results.append(compare(name, {s: (['./' + name], d) for s, d in at.items()}, o))
    else:
        with tempfile.TemporaryDirectory(dir=ROOT + '/build') as dir:
            commands = {}
            for s in SYSTEMS:
                env = {**os.environ, 'CFLAGS': os.environ.get('CFLAGS', '') + ' -DTIME_PAUSES', 'TOWER_GC': 'copying' if s == 'tower' else s}
                subprocess.run([ROOT + '/bin/tower', o.names[0], '-o', f'{dir}/{s}'], env=env, check=True)
                commands[s] = ([f'{dir}/{s}'] + o.names[1:], dir)
            results.append(compare(' '.join([os.path.basename(o.names[0])[:-4]] + o.names[1:]), commands, o))
    results = [r for r in results if r]
    if len(results) > 1:
        total = lambda f: ' → '.join(f'{sum(f(r[s]) for r in results):.1f}' for s in SYSTEMS)
        ratios = [r[SYSTEMS[1]]['time'] / r[SYSTEMS[0]]['time'] for r in results if min(r[s]['time'] for s in SYSTEMS) > 0]
        print(f'\n{len(results)} programs: time {total(lambda r: r["time"])} s, collector {total(lambda r: sum(t for _, t in r["pauses"]) / 1000)} s; '
              f'geometric mean of the ratios of time {statistics.geometric_mean(ratios):.3f}')
    sys.exit(0 if results else 1)


if __name__ == '__main__':
    main()
