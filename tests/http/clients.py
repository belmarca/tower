"""Clients of bench/http/server.scm, good and bad ones.

    clients.py server directory     start the server, with files in this new directory, and try it

Nothing here depends on how fast the machine is: the server for most of it waits for 10 seconds and more, and
where we wait for something that it will do, we ask until it is so. Only what is about time limits talks to
another server, which waits for no more than half a second.
"""
import atexit, os, re, socket, struct, subprocess, sys, threading, time

checks = 0
def check(what, got, expected):
    global checks
    checks += 1
    if got != expected: raise SystemExit(f'{what}:\n  expected {expected!r:.300}\n  got      {got!r:.300}')

def until(what, condition):             # it must become true, but nobody knows when
    end = time.time() + 60
    while not condition():
        if time.time() > end: raise SystemExit(f'it never happens: {what}')
        time.sleep(.01)

class Server:
    def __init__(self, program, *arguments):
        self.process = subprocess.Popen([program, *arguments], stdout=subprocess.PIPE, stderr=open(arguments[2] + '.errors', 'w'), text=True)
        atexit.register(self.process.kill)              # if a check fails; else it has ended
        self.port = int(re.fullmatch(r'http://127\.0\.0\.1:(\d+)/\n', self.process.stdout.readline())[1])
        c = self.connect()              # when it has answered, and opened its log, it has all the files that it keeps
        c.send(get('/calc/1', 'Connection: close'))
        c.gone()
        until('it opens its log', lambda: os.path.exists(arguments[2]))
        self.files_at_start = self.files()
    def files(self): return len(os.listdir(f'/proc/{self.process.pid}/fd'))
    def connect(self, buffer=None): return Client(self.port, buffer)
    def stop(self):
        check('the server is still running', self.process.poll(), None)
        self.process.terminate()
        self.process.wait()

class Client:
    def __init__(self, port, buffer):
        self.socket, self.seen = socket.socket(), b''
        self.socket.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        if buffer: self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, buffer)
        self.socket.settimeout(60)
        self.socket.connect(('127.0.0.1', port))
    def send(self, text): self.socket.sendall(text)
    def more(self):
        b = self.socket.recv(65536)
        self.seen += b
        return b
    def answer(self, body=True):        # status, headers, body
        while b'\r\n\r\n' not in self.seen:
            if not self.more(): raise SystemExit(f'no whole answer: {self.seen!r:.300}')
        head, self.seen = self.seen.split(b'\r\n\r\n', 1)
        first, *lines = head.decode().split('\r\n')
        check('version', first[:9], 'HTTP/1.1 ')
        headers = dict(l.split(': ', 1) for l in lines)
        check('no header twice', len(headers), len(lines))
        length = int(headers.get('Content-Length', 0)) if body and first[9:12] != '304' else 0
        parts, have = [self.seen], len(self.seen)
        while have < length:            # not +=, it is large
            b = self.socket.recv(1 << 20)
            if not b: raise SystemExit(f'{have} bytes of {length}')
            parts.append(b); have += len(b)
        all = b''.join(parts)
        self.seen = all[length:]
        return int(first[9:12]), headers, all[:length]
    def ended(self):                    # no more bytes, and the connection closed in an orderly way
        return self.seen == b'' and self.more() == b''
    def gone(self):                     # closed, in whatever way
        try:
            while self.socket.recv(1 << 20): pass
        except ConnectionResetError: pass
        return True
    def break_off(self):                # as if the program had been killed with bytes unread
        self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack('ii', 1, 0))
        self.socket.close()

def get(path, *headers, method='GET', version='1.1'):
    return '\r\n'.join([f'{method} {path} HTTP/{version}', 'Host: here', *headers, '', '']).encode('latin-1')

program, directory = sys.argv[1:]
root = directory + '/www'
os.makedirs(root + '/sub')
contents = {'small.txt': b'small\n' * 100, 'empty.css': b'', 'at-limit.html': b'x' * 16384, 'above.js': b'y' * 16385, 'a b+%.txt': b'escaped',
            'large.bin': bytes(range(256)) * 65536, 'sub/index.html': b'<p>index', 'sub/noend': b'?', '.hidden': b'h', 'e.d/.x': b'e'}
os.mkdir(root + '/e.d')
for name, text in contents.items():
    with open(f'{root}/{name}', 'wb') as f: f.write(text)
with open(directory + '/secret', 'w') as f: f.write('secret')
for link, to in ('inside', 'small.txt'), ('outside', '../secret'), ('absolute', directory + '/secret'), ('up', '..'), ('round', 'round'):
    os.symlink(to, f'{root}/{link}')
os.mkfifo(root + '/pipe')
s = Server(program, root, '0', directory + '/log')

# ---- Files
types = {'txt': 'text/plain; charset=utf-8', 'css': 'text/css; charset=utf-8', 'html': 'text/html; charset=utf-8', 'js': 'text/javascript; charset=utf-8'}
kept = s.connect()                      # one connection for all of these
for name, text in contents.items():
    path = '/' + name.replace('%', '%25').replace(' ', '%20')
    kept.send(get(path))
    status, headers, body = kept.answer()
    check(name, (status, len(body), body == text), (200, len(text), True))
    check(name + ', type', headers['Content-Type'], types.get(name.split('.')[-1], 'application/octet-stream'))
    check(name + ', connection', headers.get('Connection'), None)
    kept.send(get(path, method='HEAD'))
    head = kept.answer(body=False)
    check(name + ', HEAD', (head[0], head[1]['Content-Length'], head[1]['Content-Type']), (200, str(len(text)), headers['Content-Type']))
    kept.send(get(path, 'if-MODIFIED-since:' + headers['Last-Modified'] + ' \t'))
    check(name + ', not modified', kept.answer()[0], 304)
    kept.send(get(path, 'If-Modified-Since: Thu, 01 Jan 1970 00:00:00 GMT'))
    check(name + ', modified', kept.answer()[2] == text, True)
def answers(status, *paths):
    for path in paths:
        kept.send(get(path))
        check(path, kept.answer()[0], status)
answers(200, '/inside', '/sub/', '/sub/../small.txt', '/small.txt?query=/../x', '/%73mall.t%78t', 'http://here/small.txt', 'HTTP://here:80/small.txt', '/./small.txt')
answers(404, '/', '/nothing', '/sub', '/pipe', '/small.txt/', '/outside', '/absolute', '/up/secret', '/round', '/../secret', '/%2e%2e/secret', '/sub/../../secret',
        '/..%2fsecret', '//etc/passwd', '/' + directory + '/secret', '/' + 'x' * 5000)
if os.getuid():
    os.chmod(root + '/sub/noend', 0)
    answers(403, '/sub/noend')

# ---- The calculator
for text, value in ('1+2*3', 7), ('(1+2)*3', 9), ('8-5-7', -4), ('2147483647', 2147483647), ('0-2147483647-1', -2147483648), ('((((7))))', 7), ('1%2B1', 2):
    kept.send(get('/calc/' + text))
    check(text, kept.answer()[::2], (200, str(value).encode()))
answers(400, *('/calc/' + t for t in ('', '2+', '(2', '2)', 'x', '2++3', '2147483647+1', '65536*65536', '9' * 60, '1+' * 40 + '1', '-1')))
check('the connection is as good as new', kept.seen, b'')

# ---- Connections: kept or not, requests in pieces, or many at once
def one(text, closes=True, server=s):
    c = server.connect()
    c.send(text)
    status, headers, body = c.answer(body=not text.startswith(b'HEAD'))
    check(f'{text!r:.80}, Connection', headers.get('Connection'), 'close' if closes else 'keep-alive' if b'HTTP/1.0' in text else None)
    if closes: check(f'{text!r:.80}, closed', c.ended(), True)
    else:
        c.send(get('/calc/1'))
        check(f'{text!r:.80}, goes on', c.answer()[2], b'1')
    return status
for text, closes in ((get('/calc/1'), False), (get('/calc/1', 'Connection: close'), True), (get('/calc/1', 'connection: x, CLOSE'), True),
                     (get('/calc/1', version='1.0'), True), (get('/calc/1', 'Connection: Keep-Alive', version='1.0'), False),
                     (b'GET /calc/1 HTTP/1.0\r\n\r\n', True), (b'\r\n' + get('/calc/1'), False), (get('/calc/1', 'Content-Length: 0'), False),
                     (get('/calc/1', version='1.7'), False), (get('/calc/1', 'Content-Length: 5') + b'12345', True)):
    check(repr(text), one(text, closes), 200)
c = s.connect()
for b in get('/calc/12*12', 'X: ' + 'y' * 50): c.send(bytes([b]))
check('byte by byte', c.answer()[2], b'144')
c.send(b''.join(get(f'/calc/{i}') if i % 10 else get('/small.txt') for i in range(500)))
for i in range(500): check(f'number {i} of many', c.answer()[2], str(i).encode() if i % 10 else contents['small.txt'])
c.send(get('/calc/1', 'Connection: close') + get('/calc/2'))
check('the last one', c.answer()[2], b'1')
check('none after it', c.gone(), True)
c = s.connect()
c.send(get('/calc/5'))
c.socket.shutdown(socket.SHUT_WR)       # it will send no more, but wants its answer
check('half closed', (c.answer()[2], c.ended()), (b'5', True))

# ---- Requests that are wrong. The answer must arrive, even if we have sent much that nobody will read.
line = b'GET /calc/1 HTTP/1.1\r\n'
for status, texts in {
    400: (b'\r\n\r\n', b'GET\r\n\r\n', b'GET /calc/1\r\n\r\n', b' GET /calc/1 HTTP/1.1\r\n\r\n', b'GET  /calc/1 HTTP/1.1\r\n\r\n', b'GET /calc/1  HTTP/1.1\r\n\r\n',
          b'GET /calc/1 http/1.1\r\n\r\n', b'GET /calc/1 HTTP/1.1 \r\n\r\n', b'GET /calc/1 HTTP/1.x\r\n\r\n', b'G@T /calc/1 HTTP/1.1\r\n\r\n', b'GET calc/1 HTTP/1.1\r\n\r\n',
          b'GET /calc/1 HTTP/1.1\nHost: x\n\n', b'GET /ca\0lc/1 HTTP/1.1\r\n\r\n', get('/%00'), get('/%'), get('/%4'), get('/%zz'), get('/a#b'), get('/\x7f'),
          line + b'\r\n', line + b'Host : x\r\n\r\n', line + b'Host: x\r\nHost: x\r\n\r\n', line + b'Host: x\r\n folded: 1\r\n\r\n', line + b'Host: x\r\nnothing\r\n\r\n',
          line + b'Host: x\r\n: x\r\n\r\n', line + b'Host: x\ry\r\n\r\n', line + b'Host: x\0\r\n\r\n', get('/calc/1', 'Content-Length: -1'), get('/calc/1', 'Content-Length: 1x'),
          get('/calc/1', 'Content-Length: 1', 'Content-Length: 2'), get('/calc/1', 'Content-Length: ' + '9' * 30), get('/calc/1', 'Content-Length: 3', 'Transfer-Encoding: chunked'),
          get('/calc/1', 'Transfer-Encoding: chunked', version='1.0'), b'\x16\x03\x01\x02\0\x01\n' + b'\0' * 300),
    405: (get('/small.txt', 'Content-Length: 9', method='POST') + b'x' * 9, get('/small.txt', 'Transfer-Encoding: chunked', method='PUT') + b'0\r\n\r\n',
          get('/small.txt', 'Content-Length: 100000', method='POST') + b'x' * 100000, get('/x', 'Connection: close', method='get')),
    431: (get('/calc/1', 'X: ' + 'x' * 16384), b'GET /' + b'x' * 100000, line + b'a: b\r\n' * 5000 + b'\r\n'),
    505: (b'GET / HTTP/2.0\r\n\r\n', b'PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n', b'GET / HTTP/0.9\r\n\r\n')}.items():
    for text in texts: check(repr(text)[:100], one(text), status)
check('nearly too long', one(get('/calc/1', 'X: ' + 'x' * 16000), False), 200)

# ---- Clients that take their time, or leave
c = s.connect(buffer=4096)
c.send(get('/large.bin'))
time.sleep(.05)                         # so that the server has to wait for us
check('a slow reader', c.answer()[2] == contents['large.bin'], True)
def leave(i):
    for k in range(20):
        c = s.connect(buffer=4096)
        c.send((b'', b'GET /sma', get('/large.bin'), get('/large.bin') * 3, get('/small.txt') * 50, b'\r', get('/calc/1'))[(i + k) % 7])
        if k % 3 == 0 and (i + k) % 7 in (2, 3): c.more()
        c.break_off() if k % 2 else c.socket.close()
failures = []
def work(i):
    try:
        c = s.connect()
        for k in range(60):
            name = ('small.txt', 'at-limit.html', 'above.js', 'empty.css')[k % 4]
            c.send(get('/' + name) + get(f'/calc/{i}*{k}'))
            check(name, c.answer()[2] == contents[name], True)
            check('product', c.answer()[2], str(i * k).encode())
            if k % 7 == 6: c.socket.close(); c = s.connect()
        c.send(get('/large.bin'))
        check('large.bin', c.answer()[2] == contents['large.bin'], True)
        c.socket.close()
    except BaseException as e: failures.append(repr(e))
def left(i):
    try: leave(i)
    except (ConnectionResetError, BrokenPipeError): pass
    except BaseException as e: failures.append(repr(e))
threads = [threading.Thread(target=f, args=(i,)) for i in range(8) for f in (work, left)]
for t in threads: t.start()
for t in threads: t.join()
check('all at once', failures, [])
for c in kept,: c.socket.close()
del c
import gc; gc.collect()                 # closes the connections that we forgot
until('all its connections and files are closed', lambda: s.files() == s.files_at_start)

c = s.connect()
c.send(get('/calc/424242'))
c.answer()
until('the log', lambda: re.search(r'^\w+, \d+ \w+ \d+ [\d:]+ GMT GET /calc/424242$', open(directory + '/log').read(), re.M))
s.stop()
messages = [l for l in open(directory + '/log.errors') if "doesn't fully support" not in l]      # that is said by the address sanitizer
check('messages', messages, [])

# ---- Time limits
s = Server(program, root, '0', directory + '/log2', '.5')
idle = [s.connect() for i in range(100)]
half = [s.connect() for i in range(100)]
for c in half: c.send(b'GET /calc/')
deaf = [s.connect(buffer=4096) for i in range(10)]
for c in deaf: c.send(get('/large.bin') * 2)
drip = s.connect()
try:
    while True: drip.send(b'x'); time.sleep(.02)        # a byte now and then does not help
except OSError: pass
for c in half: check('half a request', (c.answer()[0], c.ended()), (408, True))
for c in idle: check('no request', c.ended(), True)
until('the server has given up all of them', lambda: s.files() == s.files_at_start)     # the deaf ones, too: they have read nothing
for c in deaf: check('deaf', c.gone(), True)
def alive():                            # if we are slower than half a second, it is right to close it
    c = s.connect()
    try:
        c.send(get('/calc/1+1'))
        return c.answer()[2] == b'2'
    except (OSError, SystemExit): return False
until('it answers', alive)
s.stop()
print(f'{checks} checks')
