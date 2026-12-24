#!/usr/bin/env python3
"""The runtime and the library must agree about the fields of records: compare the numbers in runtime/c/runtime.h, and the
constants %record:field in lib/, with the definitions of the records."""
import glob, os, re, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
read = lambda path: open(os.path.join(root, path)).read()
library = ''.join(re.sub(r';.*', '', read(path)) for path in sorted(glob.glob(root + '/lib/*.scm')))
c_name = lambda name: name.replace('-', '_')

position, records = {}, set()
for name, fields in re.findall(r'\(define-record ([^\s()]+)([^()]*)\)', library):
    records.add(name)
    for i, field in enumerate(fields.split()): position[c_name(name + '_' + field)] = i + 1

enum = re.search(r'tests/compiler/records.py.*?enum \{(.*?)\}', read('runtime/c/runtime.h'), re.S).group(1)
used = re.findall(r'(\w+) = (\d+)', enum)
used += [(c_name(r + '_' + f), n) for r, f, n in re.findall(r'\(define %([\w-]+):([\w-]+) (\d+)\)', library) if r in records]
wrong = [(name, n) for name, n in used if position.get(name) != int(n)]
for name, n in wrong: print('FAILED: %s is field %s, not %s' % (name, position.get(name), n))
if len(used) < 5: sys.exit('FAILED: found only %d numbers of fields' % len(used))
print('records: %d fields' % len(used))
sys.exit(bool(wrong))
