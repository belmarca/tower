"""Libraries of R7RS that change while the REPL has them: (import (m)) again loads the new ones, and those that import them."""
import os, subprocess, sys, tempfile

TOWER = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../bin/tower')
with tempfile.TemporaryDirectory() as directory:
    def write(name, text):
        with open(os.path.join(directory, name), 'w') as f: f.write(text)
    body = '(define (answer) (quote %s))'
    m = '(define-library (m) (export answer twice) (import (scheme base)) (include "m-body.scm")\n (begin (define-syntax twice (syntax-rules () ((_ e) (list %s))))))'
    write('m-body.scm', body % 'old'); write('m.sld', m % 'e e')
    write('n.sld', '(define-library (n) (export both) (import (scheme base) (m)) (begin (define (both) (twice (answer)))))')
    repl = subprocess.Popen([TOWER, '--tower'], cwd=directory, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    count = 0
    def ask(line, *wanted):                # all that comes until it has answered; so the files change only after that
        global count
        count += 1
        repl.stdin.write(f"{line}\n(list 'answered {count})\n"); repl.stdin.flush()
        got = ''
        while f'(answered {count})' not in got:
            line_read = repl.stdout.readline()
            if not line_read: sys.exit(f'reload: the REPL has ended: {got}')
            got += line_read
        for w in wanted:
            if w not in got: sys.exit(f'reload: {line}: {got!r} lacks {w!r}')
        return got
    if '(use "file")' in ask(',help', '(import (library))'): sys.exit('reload: ,help offers what R7RS does not have')
    ask('(import (n) (only (m) answer))')
    ask('(define (ask) (answer))'); ask(',compile ask', 'compiled 1 procedure ')
    ask('(list (ask) (both))', '(old (old old))')
    write('m-body.scm', body % 'new')
    ask('(import (n))', 'loaded again', '(m)', '(n)')
    ask('(list (ask) (both))', '(new (new new))')
    if 'loaded again' in ask('(import (n))'): sys.exit('reload: loaded again, but nothing has changed')
    write('m.sld', m % 'e e e')            # a macro: (n) has used it
    ask('(import (m))', 'loaded again'); ask('(both)', '(new new new)')
    write('m-body.scm', '(define (answer) (')
    ask('(import (m))', 'm-body.scm:1', 'end of file'); ask('(ask)', 'new')      # what was there still works
    write('m-body.scm', body % 'mended')
    ask('(import (m))', 'loaded again', '(n)'); ask('(list (ask) (both))', '(mended (mended mended mended))')
    repl.stdin.close()
    if repl.wait(60) != 0: sys.exit(f'reload: status {repl.returncode}')
