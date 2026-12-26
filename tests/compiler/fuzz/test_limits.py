#!/usr/bin/env python3
"""The fuzzer must survive its programs: some that print, allocate or run forever.

One of them once filled the memory of the machine, through a fuzzer that kept all
its output."""
import os, resource, subprocess, sys, tempfile, time

from fuzz import HEADER, ROOT, outcomes
from limited import OUTPUT, run
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

failures = 0


def check(what, ok):
    global failures
    if not ok:
        failures += 1
        print('FAILED:', what)


def stopped(what, command, status, seconds=5, megabytes=200):
    start = time.monotonic()
    got, out, err = run(command, seconds, megabytes)
    check(f'{what}: {got}', got == status and len(out) <= OUTPUT and time.monotonic() - start < seconds + 3)


stopped('prints forever', ['yes'], 'too much output', 20)
stopped('prints errors forever', ['sh', '-c', 'yes >&2'], 'too much output', 20)
stopped('allocates forever', [sys.executable, '-c', 'l = []\nwhile 1: l.append(bytearray(10 ** 6))'], 'too much memory', 20)
stopped('allocates in a child', ['sh', '-c', f'{sys.executable} -c "l = []\nwhile 1: l.append(bytearray(10 ** 6))"; true'], 'too much memory', 20)
stopped('waits forever', ['sleep', '100'], 'timeout', 1)
stopped('waits forever in a child, without output', ['sh', '-c', 'exec >&- 2>&-; sleep 100; true'], 'timeout', 1)
stopped('ends', ['sh', '-c', 'exit 3'], 3)

# When it is stopped itself, nothing goes on.
limited = [ROOT + '/tests/compiler/fuzz/limited.py', '60', '200']
p = subprocess.Popen(limited + limited + ['sh', '-c', 'sleep 77.125; sleep 77.125'])
time.sleep(1)
p.terminate()
p.wait()
time.sleep(.2)
check('something goes on', subprocess.run(['pgrep', '-f', 'sleep 77.125'], stdout=subprocess.DEVNULL).returncode == 1)

# Whatever happens in one case, the others still have their outcomes.
with tempfile.TemporaryDirectory() as tmp:
    path = tmp + '/program.scm'
    with open(path, 'w') as f:
        f.write(HEADER + '''
(define (allocate l) (allocate (cons (make-vector 1000 0) l)))
(run-test 0 (lambda () 'first))
(run-test 1 (lambda () (let loop () (display "again and again ") (loop))))
(run-test 2 (lambda () 'second))
(run-test 3 (lambda () (allocate '())))
(run-test 4 (lambda () (let loop () (loop))))
(run-test 5 (lambda () 'last))
''')
    status, _, err = run([ROOT + '/bin/tower', '--whole', path, '-o', tmp + '/program'], 600, 1500, env={**os.environ, 'OPT': '-O0', 'JOBS': '1'})
    check(f'compiling: {status} {err[-300:]}', status == 0)
    # A compiled program knows its limit (TOWER_MEMORY), and ends the case itself.
    memory_error = 'error #<condition (memory "out of memory" ())>\n'
    for name, command, too_much in (('seed', [ROOT + '/build/seed', path], 'STOPPED: too much memory'),
                                    ('compiled', [tmp + '/program'], memory_error)):
        got = outcomes(command, timeout=3, memory=200)
        check(f'{name}: {got}', got == {0: 'value first\n', 1: 'STOPPED: too much output', 2: 'value second\n',
                                        3: too_much, 4: 'STOPPED: timeout', 5: 'value last\n'})

check('our own memory', resource.getrusage(resource.RUSAGE_SELF).ru_maxrss < 200 << 10)      # KB
print('limits: ' + (f'{failures} failures' if failures else 'all good'))
sys.exit(failures > 0)
