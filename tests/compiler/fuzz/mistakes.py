#!/usr/bin/env python3
"""Small programs with one mistake each: does everything that runs them say the same, and well?

    mistakes.py [--first N] [--count N] [--jobs N] [--kinds arity,type,unbound,form,text,export]
                [--modes run,separate,c,whole,repl] [--build DIR] [--r7rs]
    mistakes.py --show N        print program N, and what each says

fuzz.py puts a hundred programs into one, so what is wrong with a program as a whole can hide
there: that nothing else calls a procedure of the library, for example. Here each program is alone.
Its mistake is a call with a wrong number of arguments (of its own procedures, the library's, or
primitives) or with a wrong type, an unbound variable, a bad form, a text that is not a datum, or
a mistake in the use of a module. It is at top level, in a procedure (which may never be called),
in a branch that is not taken, or in a module.

Expected, of tower run, of the executable (compiled separately, and as a whole), and of the REPL:
  - no message from inside: of the IR checker, the C compiler, with frames in src/; no signal;
  - all of them print the same, and the same first line of the message;
  - where the program runs at all, the seed prints the same too, and the same message, apart
    from what it does not know (names, parameters and positions of procedures);
  - when the program is refused, that is with the line of the mistake.
A mistake in a procedure of the user is found when it is called, a wrong number of operands for a
primitive by the compiler, so there the seed is not asked.

Mode c is --whole as far as the C code: what the compiler says, without gcc, which takes seconds for
the whole library each time. So whole itself is not one of the modes if you do not ask for it.

--r7rs: programs in R7RS, without the seed. Their calls are of any name that (scheme base) and the
others export, also of syntax, with any number of arguments; kinds call,unbound,form,text,import.
"""
import argparse, os, random, re, shutil, sys, threading
from concurrent.futures import ThreadPoolExecutor

from limited import run, stop_all_on_signals
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
KINDS, KINDS_OF_R7RS = ('arity', 'type', 'unbound', 'form', 'text', 'export'), ('call', 'call', 'unbound', 'form', 'text', 'import')
MODES = ('run', 'separate', 'c', 'repl')

# ---- What there is to call

# They wait, end the program, change the compiler or the machine, or their results are never the same.
NOT_CALLED = set('''sleep exit wait-for-input wait-for-output export-library hide-program exact-numbers exact-library
    run-program program-output program-directory show-threads backtrace gensym read-program note-place! current-thread
    command-line file-time list-directory list-files environment-variable specialize advise unadvise trace untrace
    procedure-position procedure-source procedure-parameters procedure-name procedure-captured procedure->string continuation-frames
    error-frames frame-name frame-position show-frames describe peek-char read-char peek-byte read-byte read-line read-all read
    thread-interrupt! thread-raise! at-exit symbol-hash string-hash make-vector make-string make-symbol call/cc apply'''.split())


def procedures():
    """{name: (least, most) arguments}, most is None if there is no limit: library and primitives."""
    library, primitives = {}, {}
    for file in re.findall(r'^\(include "(.*?)"\)', open(ROOT + '/lib/all.scm').read(), re.M):
        for name, parameters in re.findall(r'^\(define \(([^\s()]+)([^()]*)\)', open(f'{ROOT}/lib/{file}').read(), re.M):
            fixed, dot, _ = parameters.partition(' . ')
            library[name] = (len(fixed.split()), None if dot else len(fixed.split()))
    text = open(ROOT + '/src/prims.scm').read()
    for name, count in re.findall(r'\(([^\s()]+) (\d)(?: [a-z ]+)?\)', text[:text.index('(define primitive-table')]):
        primitives[name] = (int(count), int(count))
    wanted = lambda table: {n: c for n, c in table.items() if n[0] != '%' and n not in NOT_CALLED}
    return wanted(library), wanted(primitives)


LIBRARY, PRIMITIVES = procedures()
CONSTANTS = ["'a", '5', '-1', '2.5', '"text"', "'(1 2 3)", "'()", '#f', '#\\a', "(vector 1 2)", 'car', '(lambda (x) x)', "'((a . 1) (b . 2))"]
RIGHT = ['(list-tail (list 1 2 3) k)', '(string-append "k = " (number->string k))', "(assq 'b '((a 1) (b 2)))", '(map (lambda (x) (* x k)) (list 1 2))',
         '(vector-ref (vector 5 6 7) k)', '(if (= k 1) "one" \'other)', '(let loop ((i 0) (l (list))) (if (< i 3) (loop (+ i 1) (cons i l)) l))',
         '(string-split "a b" #\\space)', '(reverse (list k 2))', '(let ((t (make-table))) (table-set! t k 3) (table-ref t k #f))']
FORMS = ['(if)', '(if k)', '(if 1 2 3 4)', '(let ((x 1) (y)) x)', '(let ((x 1 2)) x)', '(let (x) x)', '(let ((5 1)) 5)', '(let x)', '(let)', '(let loop)',
         '(lambda)', '(lambda (x))', '(lambda (x 5) x)', '(lambda (x x) x)', '(quote)', '(quote 1 2)', '(set! k)', '(set! 5 1)', '(set! k 1 2)', '(set!)',
         '(define)', '(define 5 1)', '(define (5) 1)', '(define x 1 2)', '(letrec ((f)) f)', '(letrec)', '(let* ((x)) x)', '(let*)', '(cond (else))', '(cond 5)',
         '(cond ())', '(case)', '(case k (1 2))', '(case k 5)', '(do)', '(do ((i 0)) )', '(do ((i 0 1 2)) (#t))', '(match)', '(match k 5)', '(match k ())',
         '(when)', '(unless)', '(begin . 5)', '(car . 5)', '(+ 1 . 2)', '()', '(quasiquote)', '(parameterize)', '(parameterize ((5)) 1)', '(let-values ((x)) x)',
         '(let-values)', '(define-macro)', '(define-macro (m))', '(define-macro m 5)', '(define-record)', '(define-record 5)', '(define-record p 5)',
         '(use)', '(use 5)', '(include)', '(include 5)', '(include "no-such-file.scm")', '(use "no-such-file.scm")', '(export)', '(export 5)',
         '(future)', '(with-mutex)', '(select 5)', '(assert)', '(while)', '(cond-expand)', '(cond-expand (else))', '(unquote k)', '(let ((x 1)) . 5)']
TEXTS = ['(print (car (list 1 2))', '(print "never ends)', '(print 1))', '(print #<procedure>)', "(print '(1 . 2 3))", "(print '( . 2))", '(print #\\nosuchname)',
         "(print '(1 . ))", '(print "bad \\q escape")', '(print #q)', "(print '#(1 2)", '#| never ends', '(print [1 2)', "(print ')", '(print #xzz)', ')', "'", '#\\', '#']
WHERE = ('top', 'top', 'called', 'called', 'uncalled', 'branch', 'value', 'handler')


class Program:
    """files: {name: lines}, the first is the main program; line: (file, number) of the mistake."""

    def __init__(self, number, kinds):
        self.rng = rng = random.Random(f'mistake {number}')
        self.kind = rng.choice(kinds)
        self.definitions = []
        self.refused = False                    # surely, by the compiler
        in_module = rng.random() < .25 and self.kind != 'text'
        mistake = getattr(self, self.kind)()
        self.where = 'top' if self.kind in ('text', 'export') else rng.choice(WHERE)
        before = [f'(define (right{i} k) {rng.choice(RIGHT)})' for i in range(rng.randint(0, 2))]
        lines = ['(print "start")'] + self.definitions + before + [f'(print (right{i} 1))' for i in range(len(before))]
        placed = {'top': [f'(print {mistake})' if self.kind in ('arity', 'type') else mistake], 'called': [f'(define (wrong k) {mistake})', '(print (wrong 1))'],
                  'uncalled': [f'(define (wrong k) {mistake})'], 'branch': [f'(define (wrong k) (if (= k 1) \'right {mistake}))', '(print (wrong 1))'],
                  'value': [f'(define wrong {mistake})', '(print wrong)'],
                  'handler': [f'(define (wrong k) {mistake})', '(print (try (lambda () (wrong 1)) (lambda (c) (list "caught" (condition->string c)))))']}[self.where]
        if 'k' in re.findall(r'[^\s()]+', mistake) and self.where in ('top', 'value'):
            lines.append('(define k 1)')
        self.mistake = mistake
        after = ['(print "end")']
        if self.kind == 'export':
            self.files = {'main.scm': lines + placed + after, 'm.scm': self.module}
            self.at = ('main.scm', len(lines) + 1)
            self.flat = None
        elif in_module:
            self.files = {'main.scm': ['(print "main")', '(use "m.scm")', '(print exported)'], 'm.scm': ['(export exported)', '(define exported 5)'] + lines + placed + after}
            self.at = ('m.scm', len(lines) + 3)
            self.flat = ['(define exported 5)'] + lines + placed + after + ['(print "main")', '(print exported)']
        else:
            self.files = {'main.scm': lines + placed + after}
            self.at = ('main.scm', len(lines) + 1)
            self.flat = self.files['main.scm']

    def constants(self, n):
        return ''.join(' ' + self.rng.choice(CONSTANTS) for _ in range(n))

    def wrong_count(self, least, most):
        return self.rng.choice([n for n in (least - 2, least - 1, least - 1, *([most + 1, most + 1, most + 2] if most is not None else [])) if n >= 0] or [None])

    def arity(self):
        rng = self.rng
        while True:
            of = rng.choice(['library', 'library', 'library', 'primitive', 'own', 'own rest', 'local', 'lambda', 'value', 'apply'])
            if of in ('library', 'primitive', 'value', 'apply'):
                name, (least, most) = rng.choice(sorted((PRIMITIVES if of == 'primitive' else LIBRARY).items()))
                n = self.wrong_count(least, most)
                if n is None:
                    continue
                self.name = name
                return {'value': f'(let ((f {name})) (f{self.constants(n)}))', 'apply': f'(apply {name} (list{self.constants(n)}))'}.get(of, f'({name}{self.constants(n)})')
            params = ['a', 'b', 'c'][:rng.randint(0, 3)]
            rest = ' . more' if of == 'own rest' and params else ''
            n = self.wrong_count(len(params), None if rest else len(params))
            if n is None:
                continue
            header, body = ' '.join(params) + rest, f'(list {" ".join(params)})'
            if of.startswith('own'):
                self.definitions.append(f'(define (own{" " if params else ""}{header}) {body})')
                return f'(own{self.constants(n)})'
            f = f'(lambda ({header}) {body})'
            return f'({f}{self.constants(n)})' if of == 'lambda' else f'(let ((f {f})) (list (f{self.constants(n)}) (f{self.constants(len(params))})))'

    def type(self):
        """The right number of arguments. They may even be right, then the results are compared."""
        name, (least, most) = self.rng.choice(sorted({**LIBRARY, **PRIMITIVES}.items()))
        self.name = name
        return f'({name}{self.constants(least + (self.rng.randint(0, 2) if most is None else 0))})'

    def unbound(self):
        return self.rng.choice(['nosuch', '(nosuch)', '(nosuch 1 2)', '(list nosuch)', '(car nosuch)', '(map nosuch (list 1 2))', '(let ((x nosuch)) 5)', '(if nosuch 1 2)',
                                '(set! nosuch 5)', '(let ((f nosuch)) (f 1))', '(lentgh (list 1))', '(begin nosuch 5)', '(m#nosuch 1)', '(let ((x 1)) (y))', '((lambda (x) (x nosuch)) car)',
                                'later', '(later 1)', '(string-append "a" (nosuch "b"))', '(+ 1 nosuch)', '(apply nosuch (list))', '(symbol-value \'nosuch)', '(else 1)', '(=> 1)'])

    def form(self):
        return self.rng.choice(FORMS)

    def text(self):
        return self.rng.choice(TEXTS)

    def export(self):
        """What is wrong is in the use of the module, or in what the module says of itself."""
        uses = [('(use "m.scm" hidden)', '(export shown)'), ('(use "m.scm" nosuch)', '(export shown)'), ('(use "m.scm") (print (hidden 1))', '(export shown)'),
                ('(use "m.scm") (print (shown))', '(export shown)'), ('(use "m.scm") (print (shown 1 2))', '(export shown)'), ('(use "m.scm" shown shown)', '(export shown)'),
                ('(use "m.scm") (set! shown 5)', '(export shown)'), ('(use "m.scm") (print (m#hidden 1))', '(export shown)'), ('(use "m.scm") (print (m#nosuch 1))', '(export shown)'),
                ('(use "m.scm") (print (shown 1))', '(export shown nosuch)'), ('(use "m.scm") (print (shown 1))', ';; no export'), ('(use "m.scm") (print (mac))', '(export shown mac)'),
                ('(use "m.scm") (print (mac 1))', '(export mac)'), ('(use "m.scm" 5)', '(export shown)'), ('(use "M.scm")', '(export shown)'), ('(use m)', '(export shown)'),
                ('(use "m.scm") (print shown2)', '(export shown)'), ('(print (shown 1))', '(export shown)'), ('(use "m.scm") (use "m.scm" nosuch)', '(export shown)')]
        use, export = self.rng.choice(uses)
        self.module = [export, '(define (shown x) (list x (hidden x)))', '(define (hidden x) (* x 2))', "(define-macro (mac x) `(hidden ,x))"]
        return use


R7RS_IMPORTS = '(import (scheme base) (scheme case-lambda) (scheme char) (scheme cxr) (scheme inexact) (scheme lazy) (scheme write))'
# They read, or give what is never the same, or is not determined.
NOT_CALLED_R7RS = set("""read-char peek-char read-line read-string read-u8 peek-u8 read-bytevector read-bytevector! char-ready? u8-ready? features read-error?
    current-input-port current-output-port current-error-port make-string make-vector make-bytevector make-list call/cc call-with-current-continuation
    dynamic-wind include include-ci""".split())
R7RS_FORMS = [f for f in FORMS if not re.match(r"\((match|define-macro|define-record|use|export|future|with-mutex|select|assert|while)\b", f)] + [
    '(guard)', '(guard (c))', '(guard 5 1)', '(guard (5) 1)', '(define-values)', '(define-values (x) 1 2)', '(define-values 5 1)', '(case-lambda (5))', '(case-lambda 5)',
    '(let-syntax)', '(let-syntax ((m)) 1)', '(let-syntax ((m 5)) 1)', '(let-syntax ((m (syntax-rules () ((_ x ...) (x))))) (m 1 2))', '(define-syntax)', '(define-syntax m)',
    '(define-syntax m 5)', '(define-syntax m (syntax-rules))', '(define-syntax m (syntax-rules () (5)))', '(let ((else #f)) (cond (else)))', '(syntax-rules)', '(syntax-error "mine" k)',
    '(define-record-type)', '(define-record-type p 5 p?)', '(define-record-type p (mk z) p? (x px))', '(define-record-type p (mk x) p? 5)', '(delay)', '(make-promise)',
    '(when #t)', '(let*-values ((5 1)) 1)', '(do ((i 0 1)) )', '(... ...)', '(list ... _)', '(cond (1 =>))', '(cond (1 => car cdr))', '(case 1 ((1) => car cdr))', '(import (scheme nosuch))',
    '(define-library (a))', '(begin)', "(quasiquote (1 (unquote 2 3)))", "(quasiquote #((unquote-splicing 5)))", '(letrec* ((x)) x)', '(parameterize ((5 1)) 1)', '(string->symbol)']
R7RS_IMPORT_MISTAKES = ['(import (scheme nosuch))', '(import (only (scheme base) nosuch))', '(import (rename (scheme base) (nosuch x)))', '(import (except (scheme base) nosuch))',
    '(import (prefix (scheme base)))', '(import (only))', '(import 5)', '(import ())', '(import scheme base)', '(import (my own))',
    '(define-library (my own) (export nosuch) (import (scheme base)) (begin (define x 1)))', '(define-library (my own) (export f) (begin (define (f) 1)))',
    '(define-library (my own) (export f) (import (scheme base)) (begin (define (f) (car))))', '(define-library (my own) (export (rename f)) (import (scheme base)) (begin (define f 1)))',
    '(define-library 5)', '(define-library (my own) 5)', '(define-library (my own) (export f) (import (scheme base)) (define (f) 1))', '(define-library (my own) (export f f) (import (scheme base)) (begin (define f 1)))']


def names_of_r7rs():
    text = open(ROOT + '/src/r7rs-names.scm').read()
    names = set()
    for library in ('base', 'char', 'cxr', 'inexact', 'lazy', 'write'):
        body = text[text.index(f'((scheme {library})') + 1:]
        names |= set(re.sub(r';.*', '', body[:re.search(r'\(\(scheme|\)\)\)', body).start()]).replace('(', ' ').replace(')', ' ').split())
    names -= {'scheme', 'base', 'char', 'cxr', 'inexact', 'lazy', 'define'}
    return sorted(names - NOT_CALLED_R7RS)


class R7RSProgram(Program):
    """The mistake is placed as in the others."""
    flat = None

    def __init__(self, number, kinds):
        self.rng = rng = random.Random(f'mistake in r7rs {number}')
        self.kind = rng.choice(kinds)
        mistake = self.import_() if self.kind == 'import' else getattr(self, self.kind)()
        self.where = 'top' if self.kind in ('text', 'import') else rng.choice(WHERE)
        lines = ['(define (print x) (write x) (newline))', '(print "start")']
        if self.where in ('top', 'value'):
            lines.append('(define k 1)')
        placed = {'top': [f'(print {mistake})' if self.kind == 'call' else mistake], 'called': [f'(define (wrong k) {mistake})', '(print (wrong 1))'],
                  'uncalled': [f'(define (wrong k) {mistake})'], 'branch': [f'(define (wrong k) (if (= k 1) \'right {mistake}))', '(print (wrong 1))'],
                  'value': [f'(define wrong {mistake})', '(print wrong)'],
                  'handler': [f'(define (wrong k) {mistake})', '(print (guard (c ((error-object? c) (list "caught" (error-object-message c))) (#t "other")) (wrong 1)))']}[self.where]
        if self.kind == 'import':               # at the start
            self.files = {'main.scm': [mistake, R7RS_IMPORTS + (' (import (my own))' if 'library' in mistake else '')] + lines + ['(print "end")']}
            self.at = ('main.scm', 1)
        else:
            self.files = {'main.scm': [R7RS_IMPORTS] + lines + placed + ['(print "end")']}
            self.at = ('main.scm', len(lines) + 2)

    def call(self):
        name = self.rng.choice(names_of_r7rs())
        return f'({name}{self.constants(self.rng.choice([0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 4, 6]))})'

    def form(self):
        return self.rng.choice(R7RS_FORMS)

    def unbound(self):
        while True:
            x = Program.unbound(self)
            if 'symbol-value' not in x:
                return x

    def text(self):
        return self.rng.choice([t for t in TEXTS if '[' not in t] + ['(print #u8(1 2 300))', '(print #u8(a))', '(print |never ends)', '(print #0)', '(print 1 . 2)'])

    def import_(self):
        return self.rng.choice(R7RS_IMPORT_MISTAKES)


# ---- Running

INSIDE = re.compile(r"IR error|intermediate representation|\bsrc/|\bcc1\b|\bgcc\b|undefined reference|\bld:|\.c:\d+|error: ‘|runtime error|Assertion|core dumped|Sanitizer|stdin")


def normalized(message, seed=False):
    message = re.sub(r'(main|m|flat)\.scm(?=:|>)', 'FILE', message)
    message = re.sub(r'output-port-\w+', 'output-port-x', message)     # which is asked first depends on the procedures in use
    message = re.sub(r'^typed:', 'FILE:', re.sub(r'error: typed:', 'error: FILE:', message))
    message = message.replace('#<procedure lambda FILE', '#<procedure FILE')
    if seed:
        message = re.sub(r'#<procedure \S+( [^>]*)?>( takes [^"\n]*?, got )?', lambda m: '#<procedure>' + (' got ' if m[2] else ''), message)
    return message


class Said:
    """What one of them made of a program."""
    def __init__(self, status, out, err):
        self.status, self.out = status, out
        lines = err.split('\n')
        self.warnings = [l for l in lines if 'warning: ' in l]
        rest = [l for l in lines if l and l not in self.warnings and l != 'tower: compiling the library, once']
        self.message = rest[0] if rest else ''
        self.raw = err

    def inside(self):
        if isinstance(self.status, str) or self.status not in (0, 65, 70):
            return f'status {self.status}'
        found = INSIDE.search(self.raw)
        return found and f'message from inside: {found[0]}'


def say(mode, program, dir):
    shutil.rmtree(dir, ignore_errors=True)
    os.makedirs(dir + '/there')
    files = {'flat.scm': [f'(include "{ROOT}/lib/all.scm")'] + program.flat} if mode == 'seed' else program.files
    r7rs = isinstance(program, R7RSProgram)
    for name, lines in files.items():
        with open(f'{dir}/{name}', 'w') as f:
            f.write('\n'.join(lines) + '\n')
    env = {**os.environ, 'TOWER_MEMORY': '1000', 'OPT': '-O0', 'JOBS': '1'}
    # the program runs in a directory of its own: it may write files
    go = lambda command, input=b'', seconds=60: run(['env', '-C', dir + '/there'] + command, seconds, 1200, input, env)
    tower = ROOT + '/bin/tower'
    text = lambda b: b.decode('utf-8', 'replace').replace(dir + '/', '')
    if mode == 'seed':
        status, out, err = go([ROOT + '/build/seed', dir + '/flat.scm'])
    elif mode == 'run':
        status, out, err = go([tower, 'run', dir + '/main.scm'])
    elif mode == 'repl':
        status, out, err = go([tower] + ['--r7rs'] * r7rs, f',load "{dir}/main.scm"\n'.encode())
        out = re.sub(rb'^.*?\n> ', b'', out, count=1, flags=re.S)
        out = re.sub(rb'(\n?)> \n?$', rb'\1', out)
    elif mode == 'c':
        status, out, err = go([tower, '--whole', dir + '/main.scm', '-c', '-o', dir + '/main.c'])
        out, err = b'', out + err
    else:                                       # the first one compiles the library as well
        status, out, err = go([tower] + ['--whole'] * (mode == 'whole') + [dir + '/main.scm', '-o', dir + '/main'], seconds=900)
        if status == 0:
            warnings = out + err
            status, out, err = go([dir + '/main'])
            err = warnings + err
    return Said(status, text(out), text(err))


def problems(program, modes, dir):
    said = {mode: say(mode, program, dir + '-' + mode) for mode in modes}
    found = [f'{mode}: {said[mode].inside()}' for mode in modes if said[mode].inside()]
    if modes and not found:
        first = modes[0]
        for mode in modes[1:]:
            a, b = said[first], said[mode]
            if mode == 'repl':                  # it prints messages where the program prints, and goes on
                want = normalized(a.out + (a.message + '\n' if a.message else ''))
                got = normalized(b.out + b.raw)
                if a.message and a.status == 65:
                    ok = re.sub(r'^error: ', '', normalized(a.message)) in got
                else:
                    ok = got.startswith(want) or want in got
                if not ok:
                    found.append(f'{mode} says something else than {first}')
            elif mode == 'c' and a.status != 65:    # it has not run
                if b.status != 0 or b.message:
                    found.append(f'c is refused, but not {first}')
                elif sorted(map(normalized, a.warnings)) != sorted(map(normalized, b.warnings)):
                    found.append(f'c has other warnings than {first}')
            elif (a.status, a.out, normalized(a.message)) != (b.status, b.out, normalized(b.message)):
                found.append(f'{mode} says something else than {first}')
            elif sorted(map(normalized, a.warnings)) != sorted(map(normalized, b.warnings)):
                found.append(f'{mode} has other warnings than {first}')
        a = said[first]
        if a.status == 65:
            file, line = program.at             # an open parenthesis or string may be noticed later
            if not (f'{file}:{line}:' in a.raw or program.kind == 'text' and re.search(re.escape(file) + r':\d+:', a.message)):
                found.append(f'refused, but not with {file}:{line}')
        elif '(set! nosuch' in str(program.files):      # an error for the seed, for the others a warning
            if 'wrong 1' in str(program.files) or program.where in ('top', 'value'):
                found += [f'{mode} does not warn' for mode in modes if 'unbound variable: nosuch' not in said[mode].raw and program.where != 'branch']
        elif program.flat:
            said['seed'] = s = say('seed', program, dir + '-seed')
            if 'unbound variable: %' not in s.out + s.message and \
                    (normalized(a.out, True), normalized(a.message, True)) != (normalized(s.out, True), normalized(s.message, True)):
                found.append(f'the seed says something else than {first}')
    for mode in list(modes) + ['seed']:
        shutil.rmtree(dir + '-' + mode, ignore_errors=True)
    return found, said


def report(number, program, found, said):
    print(f'==== {number}: {program.kind}, {program.where}: ' + '; '.join(found))
    for name, lines in program.files.items():
        print(f'---- {name}\n' + '\n'.join(lines))
    for mode, s in said.items():
        print(f'---- {mode}: status {s.status}')
        for l in (s.out[-1500:] + '\n' + s.raw[:1500]).split('\n'):
            if l:
                print('   ', l[:400])
    sys.stdout.flush()


def group(found, said):
    """What is wrong, without what differs from program to program: for a table at the end."""
    s = next((s for s in said.values() if s.inside()), next(iter(said.values())))
    message = re.sub(r"'.*?'|\(proc .*?\)|#<.*?>|[^ ]*\.scm\S*|\d+|\(.*", '_', normalized(s.message))
    return re.sub(r'(main|m)\.scm:\d+', 'its line', '; '.join(found)) + ' | ' + message[:80]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--first', type=int, default=0)
    p.add_argument('--count', type=int, default=100)
    p.add_argument('--jobs', type=int, default=2)
    p.add_argument('--kinds', help='all of ' + ', '.join(KINDS))
    p.add_argument('--modes', default=','.join(MODES))
    p.add_argument('--build', default=ROOT + '/build/mistakes')
    p.add_argument('--show', type=int)
    p.add_argument('--r7rs', action='store_true')
    o = p.parse_args()
    stop_all_on_signals()
    make = R7RSProgram if o.r7rs else Program
    kinds, modes = o.kinds.split(',') if o.kinds else KINDS_OF_R7RS if o.r7rs else KINDS, o.modes.split(',')
    o.build = os.path.abspath(o.build)
    os.makedirs(o.build, exist_ok=True)

    def one(number):
        program = make(number, kinds)
        return (number, program, *problems(program, modes, f'{o.build}/{"r7rs-" * o.r7rs}{number}'))
    if o.show is not None:
        report(*one(o.show))
        return
    bad, groups = 0, {}
    with ThreadPoolExecutor(o.jobs) as pool:
        for number, program, found, said in pool.map(one, range(o.first, o.first + o.count)):
            if found:
                bad += 1
                groups.setdefault(group(found, said), []).append(number)
                report(number, program, found, said)
    for g, numbers in sorted(groups.items(), key=lambda g: -len(g[1])):
        print(f'{len(numbers):4} {g}: {", ".join(map(str, numbers[:8]))}')
    print(f'{o.count} programs with a mistake, {bad} where something is wrong')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
