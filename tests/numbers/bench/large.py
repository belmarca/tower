#!/usr/bin/env python3
"""The same computations as large.scm, with the integers of Python."""
import sys, time
sys.set_int_max_str_digits(0); sys.setrecursionlimit(10000)
P = 1000000007
def product(a, b):
    if a == b: return a
    m = (a + b) // 2
    return product(a, m) * product(m + 1, b)
def simple(n):
    r = 1
    for i in range(1, n + 1): r *= i
    return r
def fib(n):
    a, b = 0, 1
    for bit in range(n.bit_length() - 1, -1, -1):
        c, d = a * (2 * b - a), a * a + b * b
        a, b = (d, c + d) if n >> bit & 1 else (c, d)
    return a
def pidigits(n):
    i, k, n1, n2, d, s = 0, 1, 1, 0, 1, 0
    while i < n:
        k2 = 2 * k + 1
        n2, d, n1, k = (n2 + 2 * n1) * k2, d * k2, n1 * k, k + 1
        if n1 <= n2:
            q3, q4 = (n1 * 3 + n2) // d, (n1 * 4 + n2) // d
            if q3 == q4:
                i, n1, n2, s = i + 1, n1 * 10, (n2 - q3 * d) * 10, (s * 10 + q3) % P
    return s
def rsa(bits, reps):
    m, e, x = 3 ** (bits * 1000 // 1585) + 2, 2 ** (bits - 1) - 12345, 7
    for i in range(reps): x = pow(x + i, e, m)
    return x % P
def timed(name, f):
    if len(sys.argv) > 1 and sys.argv[1] not in name: return
    best = 1e30
    for _ in range(3):
        t = time.perf_counter(); r = f(); best = min(best, time.perf_counter() - t)
    print(name, round(best * 1000, 3), len(r) if isinstance(r, str) else r % P, flush=True)
f = product(1, 100000); s = str(f)
timed('factorial-20000-simple', lambda: simple(20000))
timed('factorial-100000', lambda: product(1, 100000))
timed('factorial-100000-print', lambda: str(f))
timed('factorial-100000-read', lambda: int(s))
timed('fibonacci-10M', lambda: fib(10000000))
if len(sys.argv) > 1 and sys.argv[1] in 'fibonacci-10M-print': g = fib(10000000); timed('fibonacci-10M-print', lambda: str(g))
timed('pidigits-3000', lambda: pidigits(3000))
timed('rsa-2048-10x', lambda: rsa(2048, 10))
timed('rsa-4096-3x', lambda: rsa(4096, 3))
