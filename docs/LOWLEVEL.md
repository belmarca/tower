# The low level

Below the language with pairs, closures and a collector there is a smaller one: untagged machine words, addresses,
loads and stores. It has the same syntax, the same macros and the same compiler. Nothing in it allocates, collects,
checks a type or fails. Parts of the runtime can be written in it once, instead of once for each host.

This is a prototype. Strings (`lib/low.scm`) and a small virtual machine (`examples/vm.scm`) use it.

## In one example

```scheme
(define-primitive (%hash-bytes (p word) (n word)) word
  (let ((h 5381))
    (for (i 0 n) (set! h (+ (* h 33) (load-byte (+ p i)))))
    (bitwise-and h #xFFFFFFFFFFFFFFF)))

(define-primitive (%string-hash (s value)) value
  (word->fixnum (%hash-bytes (string-object-bytes s) (string-object-length s))))

(define (string-hash s) (if (string? s) (%string-hash s) (%trap 'string-hash s #f)))
```

The first procedure works on words: `p` is an address. The second connects the two worlds: it takes a value and
returns one. The third is ordinary code, and checks what the others trust. This is the C code of the first:

```c
inline word p_hash_bytes(word p, word n)
{
    word h = 5381;
    word end = n;
    word i = 0;
  loop:
    if ((sword)i < (sword)end) {
        h = (h * 33) + BYTE_AT_ADDRESS(p + i);
        i = i + 1;
        goto loop;
    }
    return h & 1152921504606846975LL;
}
```

(without the numbers that make names unique, and two pairs of braces).

## One form

    (define-primitive (name (parameter type) ...) result body ...)

defines **a new primitive**: an operation like `car`, except that its definition is written in the language and not
in a table of the back end. This is the whole idea, and the rules follow from it:

- It is one step for the rest of the system. It cannot be interrupted, and no collection happens while it runs, so
  addresses of objects are good until it returns, and not longer.
- So it cannot allocate, and cannot call ordinary procedures. It can call low-level procedures defined before it, and
  itself. Work that takes long is done in portions: `run-steps!` in `examples/vm.scm` returns after some number of
  steps, and an ordinary loop calls it again.
- It does not check its arguments. The ordinary procedure around it does. Policy is above, mechanism below.
- Ordinary code can use it if all its types are `value` or `double`: it is called without a frame or a test, and is
  inlined by the C compiler. As a value (`(map f l)`) it is a procedure like any other. Primitives with words in their
  signature are only for other low-level procedures.

A body has the core forms: `let`, `if`, `begin`, `set!`, named `let`, local procedures if they are loops or called
from one place, and all macros that expand to these (`cond case and or let* do while`). There are no closures and no
global variables. Recursion uses the stack of the host, and tail calls of other procedures are not guaranteed: loops
are named `let`s.

## Types

| type | what it is | literals |
|---|---|---|
| `word` | 64 bits. Addresses, bytes and truth values from a field are words too | `5` `-1` `#xFF` |
| `double` | a floating point number | `1.5` |
| `value` | a tagged value, that the rest of the system understands | `#t` `()` `#\a` `"text"` `'(1 2)` `'name` |
| `void` | nothing; only as a result | |

The language around has no types, and gets none. They are written in one place, the head of `define-primitive`.
Inside, each type follows from the text in one pass from top to bottom: literals and parameters have one, and so does
the result of each operation. A `let` variable has the type of its value, a loop variable that of its first value.
Nothing is solved or guessed. The only surprise is that a literal `5` is a word and not the fixnum 5, which is
`(word->fixnum 5)`.

What an operator means depends on the types of its operands, by a table (`low-operations` in `src/low.scm`). `+` on
two words is a machine addition, on two doubles that of doubles, and on a value there is none:

    define-primitive: no such operation: (+ value word), in (f (x value))

The check is local, about 60 lines in `src/low.scm`, and the same pass is run again by `ir-check` on the finished code:
then there must be nothing to complain about and nothing to change. In ordinary procedures `ir-check` refuses every
operation on words. So a raw word cannot get into a frame, a closure or a heap object, except by `word->value` or
`store!`, which are the promises that somebody makes by hand.

## Operations

| operation | C | x86-64 | JavaScript |
|---|---|---|---|
| `+ - *` | the same, wrapping | `add sub imul` | `BigInt.asIntN(64, a + b)`, or two halves |
| `quotient remainder` (signed; not by 0) | `/ %` | `idiv` | the same on BigInt |
| `bitwise-and bitwise-or bitwise-xor` | `& \| ^` | `and or xor` | the same |
| `shift-left shift-right unsigned-shift-right` (by 0 to 63) | `<< >>` | `shl sar shr` | the same, with `asUintN` |
| `= < > <= >=` (signed), `unsigned<` | the same, with casts | `cmp`, `jl` or `jb` | the same, with `asUintN` |
| `(load p) (store! p x)` | `*(word *)p` | `mov` | `memory.getBigInt64(p, true)`: a DataView |
| `(load-byte p) (store-byte! p x)` | `*(unsigned char *)p` | `movzx`, `mov` | `bytes[p]` |
| `(load-double p) (store-double! p x)` | `*(double *)p` | `movsd` | `memory.getFloat64(p, true)` |
| `(copy-bytes! to from n)` (may overlap) | `memmove` | `rep movsb`, or a loop | `bytes.copyWithin` |
| `(value->word v) (word->value w)` | nothing | nothing | see below |
| `(word->double w) (double->word x)` | casts | `cvtsi2sd cvttsd2si` | `Number`, `BigInt(Math.trunc(x))` |
| `+ - * / = < > <= >= flsqrt flfloor` on doubles | the same | `addsd`... | the same |
| `(eq? a b)` on values | `==` | `cmp` | `===` |

There is no operation that is about C, and none that a machine lacks. C sees plain functions, static in effect, that
the C compiler inlines; an assembler would see registers and labels, as the code is already in the form of the
[IR](IR.md): `let`, `if`, `join`, `loop`, `goto`, with atoms as operands.

A target whose values are not words in memory, as JavaScript with its own objects would be, can do everything but
`value->word` and `word->value`. There, the part of `lib/low.scm` about strings makes no sense: strings are then the
business of its runtime. That is the limit of "once for all hosts": *once for all hosts with memory*. WebAssembly is one.

## Abstractions are macros

`lib/low.scm` has two, and they are ordinary macros:

```scheme
(for (i from to [step]) body ...)

(define-layout (symbol-object value 2)          ; what a value with tag 2 points to
  (header word) (value value) (name value) (hash word))
```

A layout describes words in memory. This one defines `symbol-object-hash`, `set-symbol-object-hash!` and so on, as
low-level procedures: `(symbol-object-hash s)` becomes one load. `(define-layout (name word 0) ...)` describes what is
at an address. A field of type `address`, the last, is where the rest begins.

**A machine from one table.** `examples/vm.scm` describes a stack machine with twelve instructions, each in one line:

```scheme
(define-vm run-steps! instructions
  (load      (i)  (-- x)     "push variable i"           (load (+ variables (* 8 i))))
  (add       ()   (a b -- c) "c = a + b"                 (+ a b))
  (jump      (to) (--)       "go on at address `to`"     (set! pc (+ code to)))
  ...)
```

A macro of 20 lines makes the interpreter from it, a low-level procedure that becomes one C function. The operands
and the stack effect are not comments: they generate the loads, the stores, and the movement of `pc` and `sp`. The
assembler, the disassembler and the manual (`vm manual`) read the same table.

## How it relates to `define-host`

[`define-host`](HOST.md) is for what belongs to somebody else: a body in the language of the host, whose arguments
are checked and converted. `define-primitive` is for what is ours: a body in our language, and nothing is converted.
A program that wants to be fast on every target uses the second, one that wants zlib uses the first. They meet in two
places: both add an operation to the table of primitives, and both are native code that the REPL has to compile
(it does so when the definition is entered).

## The runtime and the seed

*The C runtime can call low-level procedures.* `%hash-bytes` and `%find-symbol` are in every compiled program, and
`runtime/c/system.c` calls them as `p_hash_bytes` and `p_find_symbol`: the same arrangement as for `%trap`, which the
runtime also takes from the library.

*The seed does not know about any of this*, and did not change. It has to run the compiler, and the compiler contains no
low-level code: it only translates it. `string=?`, `string-hash` and `string-copy!` are part of the contract in
[LANGUAGE.md](LANGUAGE.md); the seed implements them in C, Gambit in Scheme, and the compiled system in `lib/low.scm`,
which only the compiler loads. This works as long as low-level code implements what the seed also has. If the *compiler*
is to use a low-level procedure of its own, the seed needs an interpreter for words. In C that would be simple, some 100
lines, as everything is a word and the types can be ignored except for `double`.

## Measurements

MEASUREMENTS

## What is missing

- Global variables of the low level, and memory that belongs to it. It works on what it is given.
- Atomic operations, and orders of memory. Without them neither the scheduler nor the parallel collector can move.
- Words of 16 and 32 bits: a row each in the table, when something needs them. Constants of more than 61 bits.
- Calling host code from low-level code. One would allow a `define-host` function whose types are words.
- Calling back: low-level code cannot say "this needs a collection". It returns, with a value that says so.

## Conclusions

CONCLUSIONS
