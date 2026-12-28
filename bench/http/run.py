#!/usr/bin/env python3
"""The web server of this directory against others: see README.md.

    bench/http/run.py                                   all of it: half an hour or more
    bench/http/run.py --share .1                        with a tenth of the time for each measurement; most of it is then the start of gxhttpd
    bench/http/run.py --system tower,go --workers 1 --only small,calc --mode close

    --system S,S     tower, gxhttpd (three times: as it is, and with two larger heaps), go, node; canned: the least that a server in C must do
    --workers N,N    processors for the server: 1,4
    --runs N         rounds; in each, every system has its turn, so that all see the same weather. The median counts: 5
    --share X        part of the time: of 2.5 seconds for each measurement
    --only W,W       small, medium, large, calc          --mode M,M     close (a connection for each request), keep
    --connections N  at the same time: 32
    --server-cpus, --client-cpus    0,2,...              otherwise: one processor of each core in one half; all of the other half, each with a thread
    --gerbil DIR     a Gerbil 0.19 that has gxhttpd in its build/ (or GERBIL in the environment); without, it is left out
    --count          no times, but system calls for each request, with strace
    --json FILE      all the samples

It starts servers on free ports of 127.0.0.1, compares every byte of every answer, stops only what it has started, and says how
busy the machine was."""
import argparse, collections, http.client, json, os, random, re, shutil, signal, socket, statistics, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SIZES = {'small': 1024, 'medium': 65536, 'large': 1048576}
WORKLOADS = [*SIZES, 'calc']
EXPRESSIONS = [('((123+45)*6-18)*(14-9)+2*3', '4956'), ('32*42+(765-45)*2-18', '2766'), ('(72-9)*(8+13)+24*63', '2835'), ('2000-9*113+(47-5)*20', '1823')]
HEAPS = {'gxhttpd': None, 'gxhttpd-512M': 'm512M', 'gxhttpd-256M,l25': 'm256M,l25'}

def cores():
    """The processors of each core."""
    result = {}
    for cpu in sorted(os.sched_getaffinity(0)):
        with open(f'/sys/devices/system/cpu/cpu{cpu}/topology/thread_siblings_list') as f:
            result.setdefault(f.read(), []).append(cpu)
    return list(result.values())

def build(systems, gerbil, tmp):
    """Compile what is needed, into build/http; the names of the systems that there are."""
    out = ROOT + '/build/http'
    os.makedirs(out, exist_ok=True)
    def run(name, *command, **options):
        result = subprocess.run(command, capture_output=True, text=True, **options)
        if result.returncode:
            sys.exit(f'{name}: {result.stdout}{result.stderr}')
    c = ['gcc', '-std=gnu23', '-O2', '-pthread']
    run('load', *c, HERE + '/load.c', '-o', out + '/load')
    have = []
    for s in systems:
        if s == 'tower':
            run(s, ROOT + '/bin/tower', '--core', HERE + '/server.scm', '-o', out + '/server')
        elif s == 'canned':
            run(s, *c, HERE + '/canned.c', '-o', out + '/canned')
        elif s == 'go':
            if not shutil.which('go'):
                print('go: not there'); continue
            run(s, 'go', 'build', '-o', out + '/server-go', HERE + '/controls/server.go', env={**os.environ, 'GOCACHE': out + '/go-cache', 'GOTOOLCHAIN': 'local'})
        elif s == 'node':
            if not shutil.which('node'):
                print('node: not there'); continue
        elif s in HEAPS:
            if not gerbil or not os.path.exists(gerbil + '/build/lib/gerbil/tools/gxhttpd.ssi'):
                print(s + ': not there, see README.md'); continue
            os.makedirs(tmp + '/gerbil', exist_ok=True)
            if not os.path.exists(tmp + '/gerbil/lib'):
                shutil.copy(HERE + '/controls/calc.ss', tmp + '/calc.ss')
                run(s, gerbil + '/run.sh', 'gxc', '-O', '-d', tmp + '/gerbil/lib', tmp + '/calc.ss', env={**os.environ, 'GERBIL_PATH': tmp + '/gerbil'})
        have.append(s)
    return have

def free_port():
    """Below those that the system gives to clients: one of them, of any program, could take it between two of our servers."""
    with open('/proc/sys/net/ipv4/ip_local_port_range') as f: first = int(f.read().split()[0])
    while True:
        port = random.randrange(max(1024, first - 10000), first)
        with socket.socket() as s:
            try: s.bind(('127.0.0.1', port))
            except OSError: continue
            return port

started = []                                                # all processes, for the end

class Server:
    def __init__(self, system, workers, cpus, port, www, tmp, gerbil):
        self.port, self.system, self.processes = port, system, []
        self.logs = tempfile.mkdtemp(prefix='log-', dir=tmp)
        log, out = self.logs + '/requests', ROOT + '/build/http'
        def start(command, cpus, i=0, **environment):
            with open(f'{self.logs}/output-{i}', 'w') as output:
                self.processes.append(subprocess.Popen(['taskset', '-c', ','.join(map(str, cpus)), *command], stdin=subprocess.DEVNULL, stdout=output,
                                                       stderr=output, start_new_session=True, env={**os.environ, **environment}))
                started.append(self.processes[-1])
        cpus = cpus[:workers]
        if system == 'tower':
            start([out + '/server', www, str(self.port), log], cpus, TOWER_CORES=str(workers))
        elif system == 'canned':
            start([out + '/canned', str(self.port), str(workers), www + '/small.txt'], cpus)
        elif system == 'go':
            start([out + '/server-go', www, str(self.port), log], cpus, GOMAXPROCS=str(workers))
        elif system == 'node':
            start(['node', HERE + '/controls/server.mjs', www, str(self.port), log, str(workers)], cpus)
        else:                                               # a process for each worker, on a processor of its own
            environment = {'GERBIL_PATH': tmp + '/gerbil'}
            call = lambda *l: '(main ' + ' '.join(json.dumps(a) for a in l) + ')'
            def gxhttpd(*options):
                return [gerbil + '/run.sh', 'env', f'GERBIL_LOADPATH={gerbil}/build/lib:{tmp}/gerbil/lib', 'gxi', *options, '-e', '(import :gerbil/tools/gxhttpd)', '-e']
            configs = [f'{tmp}/gxhttpd-{workers}-{i}' for i in range(workers)]
            making = [subprocess.Popen([*gxhttpd(), call('config', '-c', c, '--root', www, '--listen', f'("inet4:127.0.0.1:{port}")', '--log-dir', c + '-log',
                                                         '--handlers', '(("/calc" . :calc))', *(['--reuse-port'] if workers > 1 else []))],
                                       stdout=subprocess.DEVNULL, start_new_session=True, env={**os.environ, **environment}) for c in configs if not os.path.exists(c)]
            started.extend(making)
            if any([p.wait() for p in making]): sys.exit('gxhttpd: cannot make its configuration')
            for i, c in enumerate(configs):
                shutil.rmtree(c + '-log', ignore_errors=True)
                start([*gxhttpd(*([f'-:{HEAPS[system]}'] if HEAPS[system] else [])), call('server', '-c', c)], cpus[i:i + 1], i, **environment)
        self.wait()

    def fetch(self, path):
        c = http.client.HTTPConnection('127.0.0.1', self.port, timeout=5)
        c.request('GET', path, headers={'Connection': 'close'})
        r = c.getresponse()
        body = r.read()
        c.close()
        return r.status, body

    def listening(self):
        """How many sockets accept connections on our port? With SO_REUSEPORT each process has one."""
        with open('/proc/net/tcp') as f: return sum(l.split()[1:4:2] == [f'0100007F:{self.port:04X}', '0A'] for l in f)

    def wait(self):
        end = time.time() + 60
        while time.time() < end:
            if any(p.poll() is not None for p in self.processes):
                break
            try:
                if self.system == 'canned' or self.fetch('/calc/1+1') == (200, b'2'):
                    if self.listening() >= len(self.processes): return
            except OSError:
                pass
            time.sleep(.05)
        for name in sorted(os.listdir(self.logs)):
            if name.startswith('output'):
                with open(f'{self.logs}/{name}') as f: print(f.read()[:2000])
        with open('/proc/net/tcp') as f: lines = [l.split() for l in f if f':{self.port:04X} ' in l]
        for (local, remote, state), n in collections.Counter((l[1] if l[1].endswith(f':{self.port:04X}') else 'other', l[2] if l[2].endswith(f':{self.port:04X}') else 'other', l[3])
                                                             for l in lines).items(): print(f'port {self.port:04X}: from {local} to {remote}, state {state}: {n}')
        if shutil.which('ss'): print(subprocess.run(['ss', '-tlnp', f'sport = :{self.port}'], capture_output=True, text=True).stdout)
        self.stop()
        sys.exit(f'{self.system}, {len(self.processes)} processes: does not answer')

    def check(self):
        """The same answers from all."""
        for e, value in [*EXPRESSIONS, ('2+3*4', '14'), ('(2+3)*4', '20'), ('8-5-7', '-4'), ('2147483647', '2147483647'),
                         *((bad, None) for bad in ('2*', '(2+3', '2x', '2147483647+1', '65536*65536', '2++3'))]:
            status, body = self.fetch('/calc/' + e)
            if (status, body) != (200, value.encode()) if value else status != 400:
                sys.exit(f'{self.system}: /calc/{e}: {status} {body[:80]}')
        if self.fetch('/nothing.txt')[0] != 404: sys.exit(f'{self.system}: not 404')

    def pids(self):
        """All processes that we have started, with their children."""
        children = collections.defaultdict(list)
        for p in os.listdir('/proc'):
            if p.isdigit():
                try:
                    with open(f'/proc/{p}/stat') as f: children[int(f.read().rsplit(')', 1)[1].split()[1])].append(int(p))
                except OSError: pass
        l = [p.pid for p in self.processes]
        for p in l: l.extend(children[p])
        return l

    def cpu(self):
        """Seconds: in the program, and in the system."""
        user = system = 0
        for p in self.pids():
            try:
                with open(f'/proc/{p}/stat') as f: fields = f.read().rsplit(')', 1)[1].split()
                user, system = user + int(fields[11]), system + int(fields[12])
            except OSError: pass
        return user / os.sysconf('SC_CLK_TCK'), system / os.sysconf('SC_CLK_TCK')

    def settle(self):
        """Wait until it has nothing left to do. The clients leave in the middle of their last answers, and to clear up after 32 large ones
        takes gxhttpd most of a second: that is not work of the next measurement."""
        quiet, before, end = 0, sum(self.cpu()), time.time() + 5
        while quiet < 3 and time.time() < end:
            time.sleep(.02)
            now = sum(self.cpu())
            quiet, before = quiet + 1 if now == before else 0, now

    def peak(self):
        """The most memory that the processes have had, MB; pages that several share count for each."""
        total = 0
        for p in self.pids():
            try:
                with open(f'/proc/{p}/status') as f: total += sum(int(l.split()[1]) for l in f if l.startswith('VmHWM'))
            except OSError: pass
        return total / 1024

    def stop(self):
        for p in self.processes:
            if p.poll() is None: p.terminate()
        for p in self.processes:
            try: p.wait(3)
            except subprocess.TimeoutExpired:
                os.killpg(p.pid, signal.SIGKILL)
                p.wait()
        end = time.time() + 10                              # the workers of Node can outlive the process that we know, and hold the port
        while self.listening() and time.time() < end: time.sleep(.005)
        shutil.rmtree(self.logs, ignore_errors=True)

def load(server, workload, mode, seconds, warm, cpus, connections, www):
    if workload == 'calc': targets = [f'/calc/{e}={value}' for e, value in EXPRESSIONS]
    else: targets = [f'/{workload}.txt=@{www}/{workload}.txt']
    before = server.cpu()
    r = subprocess.run([ROOT + '/build/http/load', '-p', str(server.port), '-c', str(connections), '-t', str(len(cpus)), '-a', ','.join(map(str, cpus)),
                        '-s', str(seconds), '-w', str(warm), *(['-k'] if mode == 'keep' else []), *targets], capture_output=True, text=True, timeout=60)
    after = server.cpu()
    server.settle()
    if not r.stdout: sys.exit(f'{server.system}, {workload}: {r.stderr}')
    result = json.loads(r.stdout)
    if r.stderr: print(f'{server.system}, {workload}, {mode}: {r.stderr.strip()}')
    result['user'], result['system'] = ((a - b) * 1e6 / max(result['all'], 1) for a, b in zip(after, before))
    return result

def count(server, workload, mode, cpus, connections, www):
    """System calls by name, for one request."""
    out = server.logs + '/strace'
    p = subprocess.Popen(['strace', '-f', '-qq', '-c', '-U', 'name,calls', '-o', out, *(x for pid in server.pids() for x in ('-p', str(pid)))], stderr=subprocess.DEVNULL)
    time.sleep(.5)
    result = load(server, workload, mode, 1, 0, cpus, connections, www)
    time.sleep(.1)
    p.send_signal(signal.SIGINT)
    p.wait()
    with open(out) as f: calls = re.findall(r'^\s*(\w+)\s+(\d+)$', f.read(), re.M)
    return [(name, int(n) / result['all']) for name, n in calls if name != 'total' and int(n) >= .02 * result['all']]

def table(samples, systems, workers, workloads, modes, unit, value):
    for w in workers:
        for mode in modes:
            print(f'\n### {unit}: {w} worker{"s" * (w > 1)}, {"a connection for each request" if mode == "close" else "connections kept"}\n')
            print('| | ' + ' | '.join(systems) + ' |\n|---|' + '--:|' * len(systems))
            for load in workloads:
                print(f'| {load} | ' + ' | '.join(value(samples[s, w, load, mode]) if samples[s, w, load, mode] else '-' for s in systems) + ' |')

def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--system', default='tower,gxhttpd,go,node'); a.add_argument('--workers', default='1,4'); a.add_argument('--runs', type=int, default=5)
    a.add_argument('--share', type=float, default=1); a.add_argument('--only', default=','.join(WORKLOADS)); a.add_argument('--mode', default='close,keep')
    a.add_argument('--connections', type=int, default=32); a.add_argument('--server-cpus'); a.add_argument('--client-cpus')
    a.add_argument('--gerbil', default=os.environ.get('GERBIL')); a.add_argument('--count', action='store_true'); a.add_argument('--json')
    a = a.parse_args()
    systems = [t for s in a.system.split(',') for t in (HEAPS if s == 'gxhttpd' else [s])]
    workers, workloads, modes = [int(w) for w in a.workers.split(',')], a.only.split(','), a.mode.split(',')
    free = cores()
    half = len(free) // 2
    numbers = lambda text, default: [int(c) for c in text.split(',')] if text else default
    client_cpus, server_cpus = numbers(a.client_cpus, sorted(sum(free[:half], []))), numbers(a.server_cpus, [c[0] for c in free[half:]])
    if max(workers) > len(server_cpus): sys.exit('not enough processors for so many workers')
    for w in workloads:
        if w not in WORKLOADS: sys.exit(f'no such workload: {w}')
    seconds, warm = 2.5 * a.share, max(.05, .25 * a.share)
    os.makedirs(ROOT + '/build/http', exist_ok=True)
    tmp = tempfile.mkdtemp(prefix='tmp-', dir=ROOT + '/build/http')     # not in /tmp: logs can be large
    samples, peaks, loads, began = collections.defaultdict(list), collections.defaultdict(list), [], time.time()
    server = None
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        www = tmp + '/www'
        os.mkdir(www)
        for name, size in SIZES.items():
            with open(f'{www}/{name}.txt', 'wb') as f: f.write((b'%s, a line of text for a benchmark of web servers\n' % name.encode() * (size // 40 + 1))[:size])
        systems = build(systems, a.gerbil, tmp)
        if not systems: sys.exit('nothing to measure')
        port = free_port()                                  # one for all, as the firewall keeps an entry for each pair of ports
        print(f'servers on processors {server_cpus[:max(workers)]}, clients on {client_cpus}, {a.connections} connections, {seconds:g} s each, load average {os.getloadavg()[0]:.1f}', flush=True)
        for run in range(1 if a.count else a.runs):
            for w in workers:
                for s in systems[run % len(systems):] + systems[:run % len(systems)]:
                    server = Server(s, w, server_cpus, port, www, tmp, a.gerbil)
                    if run == 0 and s != 'canned': server.check()
                    first = 'small' if s == 'canned' else workloads[0]
                    if a.count:
                        for l in workloads if s != 'canned' else ['small']:
                            for mode in modes:
                                calls = count(server, l, mode, client_cpus, a.connections, www)
                                print(f'{s}, {w}, {l}, {mode}: {sum(n for _, n in calls):.1f} = ' + ' + '.join(f'{n:.2f} {name}' for name, n in calls), flush=True)
                    else:
                        load(server, first, 'close', .1, max(.1, a.share), client_cpus, a.connections, www)    # warm up
                        for l in workloads if s != 'canned' else ['small']:
                            for mode in modes:
                                samples[s, w, l, mode].append(load(server, l, mode, seconds, warm, client_cpus, a.connections, www))
                        peaks[s, w].append(server.peak())
                    server.stop()
                    server = None
                    loads.append(os.getloadavg()[0])
        if a.count: return
        middle = lambda l, key: statistics.median(r[key] for r in l)
        table(samples, systems, workers, workloads, modes, 'Requests/s', lambda l: f'{middle(l, "rate"):.0f}' + '*' * (middle(l, 'busy') > .9))
        print('\n*: the clients were busy for more than 90% of the time, so the server may be faster.')
        table(samples, systems, workers, workloads, modes, 'CPU time of the server for a request, µs, in the program + in the system',
              lambda l: f'{middle(l, "user"):.1f} + {middle(l, "system"):.1f}')
        table(samples, systems, workers, workloads, modes, 'Latency, µs, median / 99%', lambda l: f'{middle(l, "p50"):.0f} / {middle(l, "p99"):.0f}')
        print('\n### Most memory, MB\n\n| workers | ' + ' | '.join(systems) + ' |\n|---|' + '--:|' * len(systems))
        for w in workers: print(f'| {w} | ' + ' | '.join(f'{max(peaks[s, w]):.0f}' for s in systems) + ' |')
        errors = sum(r['errors'] for l in samples.values() for r in l)
        print(f'\nMedians of {a.runs} runs in {time.time() - began:.0f} s, load average {min(loads):.1f} to {max(loads):.1f}, errors: {errors}')
        if a.json:
            with open(a.json, 'w') as f:
                json.dump({'loads': loads, 'samples': [{'system': s, 'workers': w, 'workload': l, 'mode': m, **r} for (s, w, l, m), rs in samples.items() for r in rs]}, f, indent=1)
        if errors: sys.exit(1)
    finally:
        for p in started:                                   # also those of a server that has not answered yet
            if p.poll() is None: os.killpg(p.pid, signal.SIGKILL)
            p.wait()
        shutil.rmtree(tmp, ignore_errors=True)

main()
