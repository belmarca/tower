#!/usr/bin/env python3
"""What the optimizer puts in the place of a call: in the C of these procedures there are so many closures made, and so many
calls of a procedure that is not known. And the programs give the right results, whoever inlined what."""
import os, re, subprocess, sys, tempfile
os.environ['TOWER_LANGUAGE'] = 'core'      # of files without imports

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
# name, source, closures, unknown calls, a call, its value
PROGRAM = [
    # A lambda goes through one procedure, and two, to the loop that calls it.
    ('through-map', '(define (through-map l k) (map (lambda (x) (* x k)) l))', 0, 0, "(through-map '(1 2) 3)", '(3 6)'),
    ('through-own', '(define (each f l) (if (null? l) 0 (+ (f (car l)) (each f (cdr l))))) (define (wrapped l f) (each f l))'
     '(define (through-own l k) (wrapped l (lambda (x) (- x k))))', 0, 0, "(through-own '(5 6) 1)", '9'),
    # So does a procedure that is defined inside, also if there are others.
    ('inner', '(define (inner l k) (define (up n) (if (> n 100) n (up (* n k)))) (define (one x) (up (+ x k))) (map one l))',
     0, 0, "(inner '(1 2) 3)", '(108 135)'),
    # One that is used twice is not there twice: the two copies of the loop call it directly.
    ('twice', '(define (twice l k) (let ((f (lambda (x) (* x k)))) (append (map f l) (map f l))))', 0, 0, "(twice '(1) 3)", '(3 3)'),
    # Neither into a loop nor into a lambda: one is made, not one each time.
    ('in-loop', '(define (in-loop n k) (let ((f (lambda (x) (* x k)))) (do ((i 0 (+ i 1)) (l \'() (cons f l))) ((= i n) l))))',
     1, 0, "(let ((l (in-loop 2 3))) (list (eq? (car l) (cadr l)) ((car l) 2)))", '(#t 6)'),
    ('in-lambda', '(define (in-lambda k) (let ((f (lambda (x) (* x k)))) (lambda () f)))',
     2, 0, "(let ((g (in-lambda 3))) (list (eq? (g) (g)) ((g) 2)))", '(#t 6)'),
    # What it refers to may change before it is called, and between.
    ('assigned', '(define (assigned l) (let* ((n 0) (f (lambda (x) (set! n (+ n x)) n))) (set! n 10) (map f l)))',
     0, 0, "(assigned '(1 2))", '(11 13)'),
    # The others are computed as before, and in the same order.
    ('order', '(define (order l) (let* ((n 1) (f (lambda (x) (* x n))) (m (begin (set! n 5) n))) (list m (map f l))))',
     0, 0, "(order '(1 2))", '(5 (5 10))'),
    # A small procedure defined inside is part of its callers, however many: see GONE.
    ('small-inner', '(define-record node left right) (define (small-inner n) (define (both x) (cons (node-left x) (node-right x)))'
     '(list (both n) (both (node-left n)) (both (node-right n))))', 0, 0,
     "(small-inner (make-node (make-node 1 2) (make-node 3 4)))", "((#<node left: 1 right: 2> . #<node left: 3 right: 4>) (1 . 2) (3 . 4))"),
    # Two that call each other, and one that calls itself, stay.
    ('mutual', '(define (mutual n) (define (e? n) (if (= n 0) #t (o? (- n 1)))) (define (o? n) (if (= n 0) #f (e? (- n 1))))'
     '(list (e? n) (o? n) (e? (+ n 1))))', 0, 0, '(mutual 7)', '(#f #t #t)'),
    # A procedure defined inside is given to `map' and called here, too: `map' gets a copy that calls it directly.
    ('known-inner', '(define (known-inner l k) (define (walk x) (if (pair? x) (map walk x) (* x k))) (list (walk 1) (map walk l)))',
     None, 0, "(known-inner '(1 (2 (3))) 2)", '(2 (2 (4 (6))))'),
    # A wrapper that is assigned is the one of now.
    ('changed', '(define (wrap f l) (map f l)) (define (changed l k) (wrap (lambda (x) (* x k)) l))', 1, None,
     "(begin (set! wrap (lambda (f l) (list (f 7)))) (changed '(1 2) 3))", '(21)'),
    # Another name for a procedure, or for a primitive, is as good as the first; but not if it is assigned.
    ('renamed', '(define (triple x) (* x 3)) (define other triple) (define another other) (define size string-length)'
     '(define (renamed s) (+ (another (size s)) (other 1)))', 0, 0, '(renamed "abcd")', '15'),
    ('later-renamed', '(define again triple) (define (later-renamed n) (again n))', 0, 1,
     "(let ((a (later-renamed 2))) (set! again (lambda (x) (- x))) (list a (later-renamed 2) (eq? other triple)))", '(6 -2 #t)'),
]
GONE = ['small_innerOVERboth']                 # nothing in C has these names
name_in_c = lambda name: name.replace('-', '_')


def parts(c, name):                             # all functions and segments that belong to it
    return ''.join(re.findall(r'^\w+\(f_(?:main_+)?' + name_in_c(name) + r'(?:OVER\w*|_\w*)?[,)][^\n]*\{\n.*?^\}', c, flags=re.M | re.S))


wrong = 0
with tempfile.TemporaryDirectory() as directory:
    source = directory + '/inline'
    with open(source + '.scm', 'w') as f, open(directory + '/seed.scm', 'w') as seed:
        seed.write(f'(include "{ROOT}/lib/all.scm") (include "{source}.scm")\n')
        f.write('\n'.join(row[1] for row in PROGRAM) + '\n(define all (list ' + ' '.join(row[0] for row in PROGRAM) + '))\n'
                + '\n'.join(f'(write {row[4]}) (newline)' for row in PROGRAM) + '\n(set! all #f)\n')
    subprocess.run([f'{ROOT}/build/tower-compiler', source + '.scm', '--library', ROOT + '/lib/', '-o', source + '.c'], check=True, timeout=300)
    with open(source + '.c') as f:
        c = f.read()
    for name, _, closures, unknown, _, _ in PROGRAM:
        code = parts(c, name)
        found = (len(re.findall(r'KIND_CLOSURE|CLOSURE_TAKING', code)), len(re.findall(r'\bCALL_|\bTAIL_CALL_', code)))
        good = code and closures in (None, found[0]) and unknown in (None, found[1])
        if '--show' in sys.argv or not good:
            print(f'{name}: {found[0]} closures, {found[1]} unknown calls' + ('' if good else f', wanted {closures}, {unknown}'))
        wrong += not good
    subprocess.run([ROOT + '/bin/tower', source + '.c', '-o', source], check=True, timeout=300)
    for name in GONE:
        if name in c:
            print(f'{name}: still there')
            wrong += 1
    for command in ([ROOT + '/build/seed', directory + '/seed.scm'], [source]):
        printed = subprocess.run(command, capture_output=True, text=True, timeout=600).stdout.split('\n')
        for row, got in zip(PROGRAM, printed + [''] * len(PROGRAM)):
            if got != row[5]:
                print(f'{row[0]}: {got}, wanted {row[5]} ({os.path.basename(command[0])})')
                wrong += 1
print(f'inline: {len(PROGRAM)} procedures' + (f', {wrong} FAILED' if wrong else ''))
sys.exit(wrong > 0)
