#!/usr/bin/env python3
"""Random programs with (declare (not safe)): those that make no error, as the seed says, have the same outcome without tests,
and all have it with --safe. The declaration stands before the definitions of each case, and (declare (safe)) after them.

    unsafe.py [--first N] [--count N]
"""
import argparse, os, re, shutil, sys, tempfile
import fuzz

CAUGHT = """(define (attempt* thunk)
  (let ((x (attempt thunk))) (if (and (pair? x) (eq? (car x) 'failed)) (display "CAUGHT")) x))
"""

def program(cases):
    return fuzz.HEADER + ''.join('\n(declare (not safe))\n' + ''.join(fuzz.text(form, number) + '\n' for form in forms)
                                 + f'(declare (safe))\n(run-test {number} test.{number})\n' for number, forms in cases)

p = argparse.ArgumentParser()
p.add_argument('--first', type=int, default=0)
p.add_argument('--count', type=int, default=100)
o = p.parse_args()
o.direct = o.records = o.control = o.arithmetic = o.no_callcc = o.specialized = False
wrong = 0
with tempfile.TemporaryDirectory(dir=fuzz.ROOT + '/build') as directory:
    cases = [(n, fuzz.case(n, 'gc', o)) for n in range(o.first, o.first + o.count)]
    with open(directory + '/seed.scm', 'w') as f: f.write(fuzz.program(cases))
    expected = fuzz.outcomes([fuzz.ROOT + '/build/seed', directory + '/seed.scm'])
    finite = [c for c in cases if c[0] in expected and not re.search('STOPPED|DIED|out of memory', expected[c[0]])]
    # An error may also be caught in the program, which then says nothing of it: a second run tells.
    with open(directory + '/seed.scm', 'w') as f:
        f.write(fuzz.HEADER + CAUGHT + fuzz.program(cases)[len(fuzz.HEADER):].replace('(attempt ', '(attempt* ').replace(' attempt ', ' attempt* '))
    caught = fuzz.outcomes([fuzz.ROOT + '/build/seed', directory + '/seed.scm'])
    good = [c for c in finite if not re.search('error|condition|limit|CAUGHT', caught.get(c[0], 'error'))
            and not re.search('handler|guard|raise|[(]try ', ' '.join(fuzz.text(f, 0) for f in c[1]))]
    for what, some in (('--safe', finite), ('--whole', good)):
        with open(directory + '/p.scm', 'w') as f: f.write(program(some))
        env = {**os.environ, 'CFLAGS': fuzz.MODES['gc'], 'OPT': '-O0', 'JOBS': '1'}
        status, out, err = fuzz.run([fuzz.ROOT + '/bin/tower', '--whole', what, directory + '/p.scm', '-o', directory + '/p'], 900, fuzz.COMPILER_MEMORY, env=env)
        if status: sys.exit(f'{what}: {status}: ' + err.decode()[-2000:])
        got = fuzz.outcomes([directory + '/p'], 120, fuzz.COMPILED_MEMORY)
        for n, _ in some:
            if '#<procedure> got ' in expected[n]: continue
            if got.get(n) != expected[n]:
                wrong += 1
                print(f'case {n} with {what}: expected {expected[n]!r}, got {got.get(n)!r}')
        print(f'unsafe programs, {what}: {len(some)}')
if len(good) < o.count / 20: sys.exit('too few programs without errors')
sys.exit(wrong > 0)
