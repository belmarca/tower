#!/usr/bin/env python3
"""Type keys at the prompt of the REPL, on a terminal of our own, and look at its screen (src/editor.scm).

    editor.py [--show]        --show: the screen after each step"""

import fcntl, os, pty, re, select, signal, struct, sys, tempfile, termios, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIMIT = 60                                        # seconds; much, for busy machines
UP, DOWN, RIGHT, LEFT, HOME, END, DELETE = "\x1b[A", "\x1b[B", "\x1b[C", "\x1b[D", "\x1b[H", "\x1b[F", "\x1b[3~"
RETURN = "\r"


class Terminal:
    """What a terminal shows, as far as the editor uses it. All characters have one column."""

    def __init__(self, columns, height):
        self.columns, self.height, self.rows, self.gone = columns, height, [[] for _ in range(height)], []       # gone: scrolled away
        self.row, self.column, self.saved, self.rest, self.pasting, self.bottom = 0, 0, (0, 0), "", False, height - 1

    def write(self, text):
        text, self.rest = self.rest + text, ""
        i = 0
        while i < len(text):
            c = text[i]
            if c == "\x1b":
                m = re.compile(r"\x1b(?:([78])|\[([?\d;]*)([A-Za-z]))").match(text, i)
                if not m:
                    self.rest = text[i:]
                    return
                i = m.end()
                if m[1]:
                    if m[1] == "7": self.saved = self.row, self.column
                    else: self.row, self.column = self.saved
                    continue
                numbers = [int(x) for x in m[2].split(";")] if re.fullmatch(r"[\d;]+", m[2]) else []
                n, what = numbers[0] if numbers else 1, m[3]
                if what == "A": self.row = max(0, self.row - n)
                elif what == "B": self.row = min(self.bottom if self.row <= self.bottom else self.height - 1, self.row + n)
                elif what == "C": self.column = min(self.columns - 1, self.column + n)
                elif what == "K": self.rows[self.row] = self.rows[self.row][:self.column]
                elif what == "J" and numbers: self.rows = [[] for _ in self.rows]
                elif what == "J":
                    self.rows[self.row] = self.rows[self.row][:self.column]
                    self.rows[self.row + 1:] = [[] for _ in self.rows[self.row + 1:]]
                elif what == "H": self.row, self.column = (numbers + [1, 1])[0] - 1 if numbers else 0, 0
                elif what == "r": self.row, self.column, self.bottom = 0, 0, (numbers[1] if numbers else self.height) - 1
                elif what in "hl": self.pasting = what == "h"
                elif what != "m": raise SystemExit(f"unexpected: {m[0]!r}")
                continue
            i += 1
            if c == "\r": self.column = 0
            elif c == "\n": self.down()
            elif c >= " ":
                if self.column == self.columns:
                    self.column = 0
                    self.down()
                line = self.rows[self.row]
                line.extend(" " * (self.column + 1 - len(line)))
                line[self.column] = c
                self.column += 1

    def down(self):
        if self.row == self.bottom:
            self.gone.append(self.rows.pop(0))
            self.rows.insert(self.bottom, [])
        elif self.row < self.height - 1: self.row += 1

    def place(self): return len(self.gone) + self.row, self.column

    def lines(self):
        """All above the last row, down to the last text or the cursor."""
        lines = ["".join(l).rstrip() for l in self.gone + self.rows[:-1]]
        while len(lines) > self.place()[0] + 1 and not lines[-1]: lines.pop()
        return lines

    def last_row(self): return "".join(self.rows[-1]).rstrip()


class Repl:
    def __init__(self, compiler, directory, columns=60, height=14):           # so low that it scrolls
        self.screen = Terminal(columns, height)
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(directory)
            os.environ.update(TERM="xterm", TOWER_HISTORY=directory + "/history", TOWER_PAGER=f"mv -t {directory}")
            command = [f"{ROOT}/build/{compiler}", "--library", f"{ROOT}/lib/", "--repl"]
            time.sleep(0.1)                       # until our parent has set the size of the terminal
            os.execv(command[0], command)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", height, columns, 0, 0))

    def read(self):
        if not select.select([self.fd], [], [], 0.1)[0]: return True
        try: data = os.read(self.fd, 65536)
        except OSError: data = b""
        self.bytes = getattr(self, "bytes", b"") + data
        try: text, self.bytes = self.bytes.decode(), b""
        except UnicodeDecodeError: return True
        self.screen.write(text)
        return bool(data)

    def expect(self, what, *last, modeline=""):
        """Wait until the last lines of the screen are these, and the cursor is where ^ is, or at the end."""
        wanted = list(last)
        place = next(((i, l.index("^")) for i, l in enumerate(wanted) if "^" in l), None)
        wanted = [l.replace("^", "") for l in wanted]
        end = time.time() + LIMIT
        while time.time() < end:
            lines = self.screen.lines()
            first = len(lines) - len(wanted)
            if lines[max(first, 0):] == [l.rstrip() for l in wanted] and re.search(modeline or "^ ♜ Tower ", self.screen.last_row()) and \
               self.screen.place() == ((first + place[0], place[1]) if place else (len(lines) - 1, len(wanted[-1]))):
                break
            if not self.read(): break
        else:
            lines = None
        if "--show" in sys.argv: print(f"--- {what}", *self.screen.lines(), self.screen.last_row(), sep="\n")
        if lines is None or not self.screen.pasting:
            raise SystemExit("\n    ".join([f"FAILED: editor, {what}: expected", *last, f"but the screen is, with the cursor at {self.screen.place()}:",
                                            *self.screen.lines(), self.screen.last_row()]))

    def type(self, *keys):
        os.write(self.fd, "".join(keys).encode())

    def ended(self):
        end = time.time() + LIMIT
        while time.time() < end and self.read(): pass
        if os.waitstatus_to_exitcode(os.waitpid(self.pid, 0)[1]) != 0: raise SystemExit("FAILED: editor: the exit code")


def control(letter): return chr(ord(letter) - 64)


def check(compiler, directory):
    r = Repl(compiler, directory)
    def step(what, keys, *last):
        r.type(*keys)
        r.expect(what, *last)

    language = "core language" if compiler == "tower-compiler" else "Tower Scheme"
    r.expect("the first prompt", "> ", modeline=f"^ ♜ Tower [0-9.]+ .* {language}  heap \\d+ MB")
    if "".join(r.screen.lines()) != ">" or r.screen.row != 0: raise SystemExit("FAILED: editor: it does not start at the top of an empty window")
    step("a value", ["(+ 1 2)", RETURN], "> (+ 1 2)", "3", "> ")
    step("the cursor in the middle", ["(* 2 3)", LEFT, LEFT, "1"], "> (* 2 1^3)")
    step("Return in the middle ends it, too", [RETURN], "> (* 2 13)", "26", "> ")
    step("the last one", [UP], "> (* 2 13)")
    step("and the one before", [UP], "> (+ 1 2)")
    step("back to what was typed", [DOWN, DOWN], "> ")
    step("lines are indented", ["(define (f x)", RETURN, "(if (> x 0)", RETURN, "x", RETURN, "(- x)))"], "> (define (f x)", "    (if (> x 0)", "        x", "        (- x)))")
    step("up in a text of several lines", [UP, UP, HOME, control("K")], "> (define (f x)", "  ^", "        x", "        (- x)))")
    step("undo", [control("_")], "> (define (f x)", "  ^  (if (> x 0)", "        x", "        (- x)))")
    step("the end of it", [DOWN, DOWN, END, RETURN], "        (- x)))", "> ")
    step("what was defined", ["(f -5)", RETURN], "> (f -5)", "5", "> ")
    step("all lines at once", [UP, UP], "> (define (f x)", "    (if (> x 0)", "        x", "        (- x)))")
    step("control-C", [control("C")], "        (- x)))", "> ")
    step("control-C is no error, nor does it lose the terminal", ["(f 7)", RETURN], "> (f 7)", "7", "> ")
    step("words", ["one two-three", "\x1bb", control("W"), "x", "\x1bf", control("W")], "> one ")
    step("the killed text", [control("Y"), control("A"), control("K"), control("Y"), control("Y")], "> one xthreeone xthree")
    step("delete", [control("U"), "abc", LEFT, LEFT, DELETE, control("A"), control("D")], "> ^c")
    step("a character of two bytes", [control("K"), '(string-length "né', LEFT, "o", RIGHT, 'e")'], '> (string-length "noée")')
    step("backspace", [LEFT, LEFT, LEFT, "\x7f"], '> (string-length "no^e")')
    step("completion", [control("U"), control("K"), "(vector-le", "\t"], "> (vector-length")
    step("of a name of ours", [control("U"), "(define forty-two 42)", RETURN, "fort", "\t", RETURN], "> forty-two", "42", "> ")
    step("the choices", [",pro", "\t", control("U"), ",un", "\t"], "> ,un", "unbreak  untrace", "> ,un")
    step("a file in a string", [control("U"), '(string-append "hist', "\t"], '> (string-append "history')
    step("a long line", [control("U"), "(string-length \"" + "abcdefghij" * 6], "> (string-length \"" + ("abcdefghij" * 6)[:42], ("abcdefghij" * 6)[42:])
    step("its end", ['")', RETURN], ("abcdefghij" * 6)[42:] + '")', "60", "> ")
    step("paste: nothing is indented, or evaluated before Return", ["\x1b[200~(define (g)\r  (f\t1))\r(g)\x1b[201~"], "> (define (g)", "    (f  1))", "  (g)")
    step("two expressions", [RETURN], "  (g)", "1", "> ")
    step("search", [control("R"), "f -"], "search f -: (^f -5)")
    step("and evaluate", [RETURN], "> (f -5)", "5", "> ")
    step("a comment and a parenthesis in it", ["(+ 1 ; one (", RETURN, "2)", RETURN], "> (+ 1 ; one (", "     2)", "3", "> ")
    r.type("(let loop () (loop))", RETURN)
    time.sleep(1)                                 # so that it runs
    while select.select([r.fd], [], [], 0)[0]: r.read()
    if not r.screen.last_row().startswith(" ♜ Tower "): raise SystemExit("FAILED: editor: no modeline while a program runs")
    step("control-C stops a program", [control("C")], *(["  0 in loop (typed:18)", "1> "] if compiler == "tower-compiler" else ["1> "]))
    r.expect("the level is in the modeline", "1> ", modeline=f"^ ♜ Tower .* {language}  level 1 \\(,q\\)")
    step("the prompt of an error", [",q", RETURN], "1> ,q", "> ")
    step("the C of a procedure is shown apart", [",c f", RETURN], "> ,c f", "> ")
    if "SEGMENT(" not in Path(directory, "f.c").read_text(): raise SystemExit("FAILED: editor: the pager did not get the C")
    step("the program can read a line", ["(begin (define l (read-line)) (string-length l))", RETURN, "seven77", RETURN], "7", "> ")
    step("several at once, the last with an arrow", ["(* 2 21)", RETURN, "(* 3 1)", LEFT, "4", RETURN], "42", "> (* 3 14)", "42", "> ")
    r.type(control("D"))
    r.ended()
    if r.screen.last_row() or r.screen.bottom != 13: raise SystemExit("FAILED: editor: the last row of the terminal is still ours at the end")

    r = Repl(compiler, directory)                 # the history is kept
    r.expect("a new session", "> ")
    r.type(control("R"), "define (f")
    r.expect("the history of another session", "search define (f: (^define (f x)", "                    (if (> x 0)", "                        x", "                        (- x)))")
    r.type(control("G"), ",q", RETURN)
    r.ended()
    if r.screen.last_row() or r.screen.bottom != 13: raise SystemExit("FAILED: editor: the last row of the terminal is still ours at the end")
    if os.stat(directory + "/history").st_mode & 0o77: raise SystemExit("FAILED: editor: others can read the history")


for compiler in ["tower-compiler", "tower-r7rs"]:
    if len(sys.argv) > 1 and sys.argv[-1].startswith("tower-") and sys.argv[-1] != compiler: continue
    with tempfile.TemporaryDirectory() as directory: check(compiler, directory)
print("editor ok")
