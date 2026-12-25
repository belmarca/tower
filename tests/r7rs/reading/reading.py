#!/usr/bin/env python3
"""Does `read' read what is there? Random texts with all of the syntax of data; we know what is in them.

    reading.py program seed count

program is reading.scm, compiled. Texts are longer than the buffer of a port, so that its ends are everywhere. Half of
them end with a mistake, whose position the message must tell.
"""
import math, os, random, subprocess, sys, tempfile
from fractions import Fraction

program, seed, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
R = random.Random(seed)

# Each of these returns the text, and what reading.scm shows.
def exact(x): return str(x.numerator) if x.denominator == 1 else f'{x.numerator}/{x.denominator}'
def inexact(x):
    if x != x: return 'nan'
    if math.isinf(x): return 'inf' if x > 0 else '-inf'
    return 'f-0' if x == 0 and math.copysign(1, x) < 0 else 'f' + exact(Fraction(x))
def to_float(q):                        # correctly rounded, whatever the size
    try: return q.numerator / q.denominator
    except OverflowError: return math.copysign(math.inf, q)

def digits(most): return ''.join(R.choice('0123456789') for _ in range(R.randrange(1, most + 1)))
def size(): return R.choice([1, 3, 5, 9, 14, 15, 16, 17, 18, 19, 20, 25, 40])
def sign(): return R.choice(['', '', '', '-', '+'])
def integer():
    s = sign() + digits(size())
    return s, str(int(s))
def ratio():
    a, b = sign() + digits(size()), digits(size())
    if int(b) == 0: b = '7'
    return f'{a}/{b}', exact(Fraction(int(a), int(b)))
def decimal():
    kind = R.randrange(4)
    s = [digits(size()) + '.' + digits(size()), '.' + digits(size()), digits(size()) + '.', digits(size())][kind]
    if kind == 3 or R.random() < .3: s += R.choice('eE') + sign() + str(R.choice([0, 1, 5, 21, 22, 23, 40, 300, 330, R.randrange(400)]))
    s = sign() + s
    x = float(s)
    if R.random() < .1:
        m, _, e = s.lower().partition('e')
        return '#e' + s, exact(Fraction(m if not m.endswith('.') else m + '0') * Fraction(10) ** int(e or 0))
    return s, inexact(x)
def radix():
    letter, base = R.choice([('x', 16), ('b', 2), ('o', 8), ('d', 10)])
    n = R.getrandbits(R.randrange(1, 90))
    s = {'x': f'{n:x}', 'b': f'{n:b}', 'o': f'{n:o}', 'd': str(n)}[letter]
    if R.random() < .3: s = s.upper()
    before = R.choice(['', '', '-', '+'])
    n = -n if before == '-' else n
    if R.random() < .2: return f'#i#{letter}{before}{s}', 'f-0' if n == 0 and before == '-' else inexact(to_float(Fraction(n)))
    return R.choice([f'#{letter}{before}{s}', f'#e#{letter}{before}{s}', f'#{letter.upper()}{before}{s}']), str(n)
def special(): return R.choice([('+inf.0', 'inf'), ('-inf.0', '-inf'), ('+nan.0', 'nan'), ('+INF.0', 'inf'), ('-0.0', 'f-0'), ('-0', '0'), ('0', '0')])

codes = lambda mark, s: mark + ''.join(f'{ord(c)}.' for c in s)
LETTERS = 'abcdefghijklmnopqrstuvwxyzABCXYZ'
SUBSEQUENT = LETTERS + '0123456789!$%&*/:<=>?^_~+-.@'
def symbol():
    kind = R.random()
    if kind < .1: s = R.choice(['+', '-', '...', '+a', '-a', '.a', '..', '+.a', '-.', '1+', '-1+', '1a', '1.2.3', '--1', '1/', '/', '+-1', 'é', 'λx', '日本'])
    else: s = R.choice(LETTERS + '!$%&*/:<=>?^_~') + ''.join(R.choice(SUBSEQUENT) for _ in range(R.choice([0, 1, 3, 7, 15, 40])))
    return s, codes('y', s)
ESCAPES = [('\\n', '\n'), ('\\t', '\t'), ('\\a', '\a'), ('\\\\', '\\'), ('\\"', '"'), ('\\|', '|'), ('\\x41;', 'A'), ('\\x3bb;', 'λ'),
           ('\\   \n  \t', ''), ('\\\n', ''), ('\\\r\n ', ''),
           ('\n', '\n'), ('\r\n', '\n'), ('\r', '\n')]
def quoted(mark):
    text, value = '', ''
    for _ in range(R.choice([0, 1, 1, 2, 4])):
        run = ''.join(R.choice(LETTERS + ' ;#()' + ("|'" if mark == '"' else '"') + ('éλ日😀' if R.random() < .2 else ' ')) for _ in range(R.choice([0, 1, 5, 9, 30, 200])))
        e = R.choice(ESCAPES) if R.random() < .4 else ('', '')
        text, value = text + run + e[0], value + run + e[1]
        if not e[1] or e[0] == '\r':    # the blanks behind it belong to it, or a newline
            text, value = text + 'x', value + 'x'
    return mark + text + mark, codes('s' if mark == '"' else 'y', value)
def character():
    names = {'space': 32, 'newline': 10, 'tab': 9, 'nul': 0, 'null': 0, 'alarm': 7, 'backspace': 8, 'delete': 127, 'escape': 27, 'return': 13}
    if R.random() < .3:
        name = R.choice(list(names)); return '#\\' + name, f'c{names[name]}'
    if R.random() < .2: n = R.choice([0x41, 0x3bb, 0x1f600]); return f'#\\x{n:x}', f'c{n}'
    c = R.choice(LETTERS + '0123456789()[]";\'|#. é日😀'); return '#\\' + c, f'c{ord(c)}'
def boolean(): return R.choice([('#t', '#t'), ('#f', '#f'), ('#true', '#t'), ('#false', '#f'), ('#T', '#t')])

ATOMS = [integer] * 4 + [ratio, decimal, decimal, radix, special, boolean, character] + [symbol] * 4 + [lambda: quoted('"')] * 2 + [lambda: quoted('|')]
def blank(some=True):
    """Blanks and comments; at least one, if some."""
    s = R.choice(['', ' ', ' ', '\n', '  ', '\t', '\r\n', '\n    ', '\f'])
    k = R.random()
    if k < .04: s += '; a comment ( " | #|\n'
    elif k < .08: s += ' #| block #| nested |# \n " ( ;|# '
    elif k < .1: s += ' #;' + R.choice(['', ' ']) + datum(1)[0] + ' '
    elif k < .11: s += ' ' * R.randrange(6000)
    return s if s or not some else ' '
OPEN = '()[]";'
def sequence(items):
    """Put blanks between them, not always where none are needed."""
    text = ''
    for t in items:
        need = text and text[-1] not in OPEN + ' \n' and t[0] not in OPEN[:5] or text[-3:-1] == '#\\' or text[-2:] == '#\\'
        text += (blank() if need or R.random() < .8 else '') + t
    return text + (blank() if R.random() < .3 or text[-3:-1] == '#\\' else '')
def datum(depth):
    k = R.random()
    if depth == 0 or k < .5: return R.choice(ATOMS)()
    if k < .6:
        t, v = datum(depth - 1)
        p, name = R.choice([("'", 'quote'), ('`', 'quasiquote'), (',', 'unquote'), (',@', 'unquote-splicing')])
        return p + (blank(False) if R.random() < .2 or t[0] == '@' else '') + t, f'({codes("y", name)} {v})'
    if k < .64:
        l = [R.randrange(256) for _ in range(R.randrange(6))]
        return '#u8(' + sequence(map(str, l)) + ')', 'b' + ('()' if not l else '(' + ' '.join(map(str, l)) + ')')
    if k < .67:                         # a label, used later; each number once in a datum
        global label
        label += 1
        n, (t, v), (u, w) = label, datum(depth - 1), datum(depth - 1)
        return f'(#{n}={t} {u} #{n}#)', f'({v} {w} {v})'
    items = [datum(depth - 1) for _ in range(R.choice([0, 1, 2, 3, 5, 9]))]
    text, values = sequence([t for t, _ in items]), ' '.join(v for _, v in items)
    if k < .75: return '#(' + text + ')', '#' + (f'({values})' if items else '()')
    if items and k < .82:
        t, v = datum(0)                 # an atom behind the dot
        return f'({text} . {t} )', f'({values} . {v})'
    a, b = R.choice(['()', '()', '()', '[]'])
    return a + text + b, f'({values})' if items else '()'

# What is wrong, and what the message says
MISTAKES = [(')', 'unexpected )'), (']', 'unexpected ]'), ('. ', 'unexpected .'), ('"abc\n def', 'end of file in the string or symbol that starts here'),
            ('|abc', 'end of file in the string or symbol that starts here'), ('(a b (c) ', 'end of file in the list that starts here'),
            ('#foo ', 'bad syntax: #foo'), ('#u8(1 256)', 'not a byte in #u8(...)'), ('#(a . b)', 'dot in a vector'), ("' ", 'nothing after this prefix'),
            ('#| a\n #| |# ', 'comment without end'), ('#; ', 'nothing after #;'), ('#!foo ', 'unknown directive: #!foo'), ('#xfg ', 'bad syntax: #xfg')]

def text_of(mistake):
    global label
    text, values, length = '', [], R.choice([50, 3000, 9000, 20000])
    while len(text) < length:
        label = 0
        t, v = datum(3)
        text += blank() + t + ' '
        values.append(v)
    text += '\n' * R.randrange(3) + ' ' * R.randrange(3)
    if mistake:
        before = text.encode()
        t, message = R.choice(MISTAKES)
        text += t
        values.append((before.count(b'\n') + 1, len(before) - (before.rfind(b'\n') + 1) + 1, message))
    return text, values

wrong = data = 0
with tempfile.TemporaryDirectory() as directory:
    for first in range(0, count, 50):
        files, wanted = [], []
        for i in range(first, min(first + 50, count)):
            text, values = text_of(i % 2)
            files.append(f'{directory}/{i}')
            with open(files[-1], 'w', encoding='utf-8', newline='') as f: f.write(text)
            wanted.append(values)
        run = subprocess.run([program, *files], capture_output=True, text=True, errors='replace', timeout=600)
        got = run.stdout.split('===\n')
        if run.returncode or len(got) != len(files) + 1:
            print('FAILED: status', run.returncode, run.stderr[-2000:], got[-1][-500:]); wrong += 1; break
        for path, values, both in zip(files, wanted, got):
            for name, lines in zip((path, 'string'), both.split('---\n')):
                lines = lines.split('\n')[:-1]
                expected = [v if isinstance(v, str) else f'error: {name}:{v[0]}:{v[1]}: {v[2]}' for v in values]
                data += len(expected)
                if lines != expected:
                    wrong += 1
                    i = next((i for i, (a, b) in enumerate(zip(lines, expected)) if a != b), min(len(lines), len(expected)))
                    if wrong < 6: print(f'WRONG, seed {seed}, file {os.path.basename(path)}, from {"a file" if name == path else "a string"}, datum {i}\n'
                                        f'    got      {" ".join(lines[i:i+1])[:400]}\n    expected {" ".join(expected[i:i+1])[:400]}')
print(f'{data} passed, 0 known deviations, {wrong} failed')   # see ../run.sh
sys.exit(wrong > 0)
