#!/usr/bin/env python3
"""Control-C in the REPL: control-c.py command..., in a terminal of its own. Prints what a user would see."""
import os, pty, re, select, signal, sys, time

master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.setsid()
    for fd in range(3): os.dup2(slave, fd)
    os.close(os.open(os.ttyname(0), os.O_RDWR))         # now it is our controlling terminal
    os.execvp(sys.argv[1], sys.argv[1:])
os.close(slave)
seen = ''

def expect(pattern):                    # wait until this is at the end of the output
    global seen
    limit = time.time() + 60
    while not re.search(pattern + r'\Z', seen):
        if not select.select([master], [], [], max(0, limit - time.time()))[0]:
            sys.exit('no %r after %r' % (pattern, seen))
        try: seen += os.read(master, 4096).decode().replace('\r\n', '\n')
        except OSError: sys.exit('it has ended, no %r after %r' % (pattern, seen))
    sys.stdout.write(seen); sys.stdout.flush(); seen = ''

def send(text): os.write(master, text.encode())

expect('> ')
for _ in range(3): send('\x03'); expect(r'\n> ')        # at the first prompt, more than once
send('(+ 1\n'); expect(r'\(\+ 1\n'); time.sleep(.2)
send('\x03'); expect(r'\n> ')                           # in the middle of an expression
send('(* 6 7)\n'); expect(r'42\n> ')
send('(let loop () (loop))\n'); expect(r'\)\n'); time.sleep(.2)
send('\x03'); expect('1> ')                             # while something runs
send('\x03'); expect(r'\n1> ')
send(',q\n'); expect(r'\n> ')
send('(read-line)\n'); expect(r'\)\n'); time.sleep(.2)  # while the program reads
send('\x03'); expect('1> ')
send(',go\n'); expect(r',go\n'); time.sleep(.2)
send('a line\n'); expect(r'"a line"\n> ')
# While it cleans up: the error that made it do so arrives when that is done.
send('(define done? #f)\n'); expect(r'\n> ')
send("(with-cleanup (lambda () (error \"arrives\")) (lambda () (let loop () (if (not done?) (loop)))))\n")
expect(r'\)\n'); time.sleep(.2)
send('\x03'); expect('1> ')
send('(show-threads)\n'); expect('1> ')
send('(set! done? #t)\n'); expect('1> ')
send(',go\n'); expect('1> ')
send(',q\n'); expect(r'\n> ')
send('\x04'); expect('\n')
print('status', os.waitpid(pid, 0)[1])
