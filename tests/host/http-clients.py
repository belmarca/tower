# Clients of examples/http.scm, good and bad ones; it runs with a patience of 1 second.
import socket, sys, time

for i in range(100):                    # until it has started
    line = open(sys.argv[1]).read()
    if line.endswith("/\n"): break
    time.sleep(.1)
port = int(line.split(":")[2].strip("/\n"))
request = b"GET / HTTP/1.1\r\n\r\n"

def connect(): return socket.create_connection(("127.0.0.1", port), timeout=20)
def ends(s):                            # does the server close the connection?
    try: return s.recv(1000) == b""
    except ConnectionResetError: return True
def answers(s): return s.recv(1000).endswith(b"thread.\n")

s = connect()
for i in range(3):
    s.sendall(request)
    assert answers(s)

silent = [connect() for i in range(200)]
half = [connect() for i in range(200)]
for c in half: c.sendall(request[:10])
drip = connect()
start = time.time()
try:                                    # a byte now and then does not help
    for i in range(100):
        drip.sendall(b"x"); time.sleep(.1)
    assert False, "it is still listening"
except OSError: pass
assert .9 < time.time() - start < 9
for c in silent + half: assert ends(c)

deaf = connect()                        # asks and asks, but reads nothing
deaf.settimeout(5)
try:
    while True: deaf.sendall(request * 1000)
except TimeoutError: assert False, "it is still waiting for us to read"
except OSError: pass

s = connect()                           # after all that
s.sendall(request)
assert answers(s)
print("ok")
