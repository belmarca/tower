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

    def __init__(self, columns):
        self.columns, self.rows, self.row, self.column, self.rest, self.pasting = columns, [[]], 0, 0, "", False

    def write(self, text):
        text, self.rest = self.rest + text, ""
        i = 0
        while i < len(text):
            c = text[i]
            if c == "\x1b":
                m = re.compile(r"\x1b\[([?\d;]*)([A-Za-z])").match(text, i)
                if not m:
                    self.rest = text[i:]
                    return
                i = m.end()
                n = int(m[1]) if m[1].isdigit() else 1
                if m[2] == "A": self.row = max(0, self.row - n)
                elif m[2] == "B": self.row = min(len(self.rows) - 1, self.row + n)
                elif m[2] == "C": self.column = min(self.columns - 1, self.column + n)
                elif m[2] == "J" and m[1] == "":
                    self.rows[self.row] = self.rows[self.row][:self.column]
                    del self.rows[self.row + 1:]
                elif m[2] == "J" or m[2] == "H":
                    self.row = self.column = 0
                    if m[2] == "J": self.rows = [[]]
                elif m[2] in "hl": self.pasting = m[2] == "h"
                elif m[2] != "m": raise SystemExit(f"unexpected: {m[0]!r}")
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
        self.row += 1
        if self.row == len(self.rows): self.rows.append([])

    def lines(self):
        return ["".join(l).rstrip() for l in self.rows]


class Repl:
    def __init__(self, compiler, directory, columns=60):
        self.screen = Terminal(columns)
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(directory)
            os.environ.update(TERM="xterm", TOWER_HISTORY=directory + "/history", TOWER_PAGER=f"mv -t {directory}")
            command = [f"{ROOT}/build/{compiler}", "--library", f"{ROOT}/lib/", "--repl"]
            time.sleep(0.1)                       # until our parent has set the size of the terminal
            os.execv(command[0], command)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 50, columns, 0, 0))

    def read(self):
        if not select.select([self.fd], [], [], 0.1)[0]: return True
        try: data = os.read(self.fd, 65536)
        except OSError: data = b""
        self.bytes = getattr(self, "bytes", b"") + data
        try: text, self.bytes = self.bytes.decode(), b""
        except UnicodeDecodeError: return True
        self.screen.write(text)
        return bool(data)

    def lines(self):
        """Without the modeline, which stands below the text that is typed."""
        lines = self.screen.lines()
        self.modeline = lines[-1] if self.screen.pasting and len(lines) > 1 else ""
        return lines[:-1] if self.modeline else lines

    def expect(self, what, *last, modeline=""):
        """Wait until the last lines of the screen are these, and the cursor is where ^ is, or at the end."""
        wanted = list(last)
        place = next(((i, l.index("^")) for i, l in enumerate(wanted) if "^" in l), None)
        wanted = [l.replace("^", "") for l in wanted]
        end = time.time() + LIMIT
        while time.time() < end:
            lines = self.lines()
            first = len(lines) - len(wanted)
            if lines[max(first, 0):] == [l.rstrip() for l in wanted] and re.search(modeline or ",help", self.modeline) and \
               (self.screen.row, self.screen.column) == ((first + place[0], place[1]) if place else (len(lines) - 1, len(wanted[-1]))):
                break
            if not self.read(): break
        else:
            lines = None
        if "--show" in sys.argv: print(f"--- {what}", *self.screen.lines(), sep="\n")
        if lines is None or not self.screen.pasting:
            raise SystemExit("\n    ".join([f"FAILED: editor, {what}: expected", *last, f"but the screen is, with the cursor at {self.screen.row}, {self.screen.column}:",
                                            *self.screen.lines()]))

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

    language = "core language" if compiler == "tower-compiler" else "Scheme R7RS"
    r.expect("the first prompt", "> ", modeline=f"^ {language}  ,help \\| ♜ Tower [0-9.]+ ")
    if r.screen.lines() != [">", r.modeline]: raise SystemExit("FAILED: editor: there is more than a prompt and the modeline")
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
    step("control-C stops a program", [control("C")], *(["  0 in loop (typed:18)", "1> "] if compiler == "tower-compiler" else ["1> "]))
    r.expect("the level is in the modeline", "1> ", modeline=f"^ {language}  level 1, ,q leaves it \\|")
    step("the prompt of an error", [",q", RETURN], "1> ,q", "> ")
    step("the C of a procedure is shown apart", [",c f", RETURN], "> ,c f", "> ")
    if "SEGMENT(" not in Path(directory, "f.c").read_text(): raise SystemExit("FAILED: editor: the pager did not get the C")
    step("the program can read a line", ["(begin (define l (read-line)) (string-length l))", RETURN, "seven77", RETURN], "7", "> ")
    step("several at once, the last with an arrow", ["(* 2 21)", RETURN, "(* 3 1)", LEFT, "4", RETURN], "42", "> (* 3 14)", "42", "> ")
    r.type(control("D"))
    r.ended()

    r = Repl(compiler, directory)                 # the history is kept
    r.expect("a new session", "> ")
    r.type(control("R"), "define (f")
    r.expect("the history of another session", "search define (f: (^define (f x)", "                    (if (> x 0)", "                        x", "                        (- x)))")
    r.type(control("G"), ",q", RETURN)
    r.ended()
    if os.stat(directory + "/history").st_mode & 0o77: raise SystemExit("FAILED: editor: others can read the history")


for compiler in ["tower-compiler", "tower-r7rs"]:
    if len(sys.argv) > 1 and sys.argv[-1].startswith("tower-") and sys.argv[-1] != compiler: continue
    with tempfile.TemporaryDirectory() as directory: check(compiler, directory)
print("editor ok")
