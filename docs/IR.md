# The intermediate representation

The front end turns a whole program into one S-expression in this language;
back ends turn it into C, x86-64 or JavaScript. It is deliberately small: a
back end is a tree walk. It can be printed (`--ir`), read back, and is checked
by `src/ir-check.scm`.

All variables are unique within a procedure (`x.12`). All calls are explicit,
all operands are atoms, and evaluation order is the order of the text.

    program := (program proc ...)            the procedure labelled `main` is the entry point
    proc    := (proc label (param ...) rest? nfree T info)
    info    := (name source-params free-names source flo-vars)

- `label` is a unique symbol. A global procedure `foo` that is never assigned
  has label `foo`.
- `rest?` is `#t` if the last param receives a list of the extra arguments.
- `nfree` is the number of captured variables; the body reads them with `(free i)`.
- `flo-vars` lists variables proven to always hold a flonum. A back end may
  keep those as raw doubles in registers (or ignore this).
- `name` is a symbol or #f, `source-params` and `free-names` lists of symbols for
  humans, `source` the original form or #f.

### Atoms

    A := x                 a variable
       | (quote d)         a constant (any datum)
       | (proc label)      the closure of a procedure with nfree = 0 (static, no allocation)

### Simple operations: no control flow, compute one value

    S := A
       | (free i)                       captured variable i of the current closure
       | (global g)                     value of a global, traps ('unbound) if unbound
       | (%global g)                    same, known to be bound
       | (set-global! g A)              result unused
       | (closure label A ...)          allocate a closure capturing the values
       | (closure-set! A i A)           patch captured variable i (recursive closures)
       | (cell A) | (cell-ref A) | (cell-set! A A)    boxes for assigned captured variables; unchecked
       | (op A ...)                     a primitive, see below

### Tail expressions: a procedure body is one of these

    T := (let x S T)                    bind x to the value of S
       | (do S T)                       evaluate S for effect
       | (call x F (A ...) T)           non-tail call, bind result to x, continue with T
       | (tail F (A ...))               tail call
       | (return A)
       | (if C T T)
       | (join j (x ...) T1 T2)         run T2, in which (goto j A ...) binds x... and runs T1
       | (loop l (x ...) (A ...) T)     bind x... and run T, in which (goto l A ...) starts over
       | (goto j A ...)
       | (tail-apply A A)               tail call A1 with the elements of list A2 as arguments
       | (return-to A A)                set the stack pointer to address A1, then return A2

    F := A                              unknown procedure: check it is one, pass the argument count
       | (known label)                  direct call; nfree = 0. Argument count already checked, and
                                        rest arguments already consed: exactly one A per param
       | (known label A)                direct call with closure A (callee has nfree > 0)

    C := A                              true unless #f
       | (op A ...)                     a primitive marked `test` below

`goto j` may occur anywhere inside T2 (or the loop body), including after
calls. All gotos are in tail position by construction. Variables in scope at the `join`
are in scope in T1. Parallel assignment semantics for goto arguments.

The binder in `let`/`call` may be `#f` if the value is unused.

## Primitives in the IR

Those of LANGUAGE.md level A, with exactly the listed number of arguments
(arithmetic is always binary; `vector` and `%record` take any number), plus the
variants below. `src/prims.scm` is the authoritative table.

**Type-specialized** (operand types proven; the only remaining check is the one noted):

    %car %cdr %set-car! %set-cdr!
    %fx+ %fx- %fx*                (overflow)
    %fx= %fx< %fx> %fx<= %fx>=    test
    %fxand %fxor %fxxor
    %fl+ %fl- %fl* %fl/           result flonum
    %fl= %fl< %fl> %fl<= %fl>=    test
    %vector-ref %vector-set!      (vector and fixnum known; bounds)
    %byte-ref %byte-set!          (string and fixnum index known; bounds, and byte must be a fixnum 0..255)
    %vector-length %string-length

`eq? pair? null? fixnum? ... = < > <= >= %record? symbol-bound?` are tests. In a value
context a test gives `#t`/`#f`.

**Raw** (the low-level dialect; used by `lib/low.scm`, never checked). An
"address" is an 8-aligned machine address seen as a fixnum (see VALUES.md):

    (%load a i)  (%store! a i v)       word at address a + i words
    (%load8 a i) (%store8! a i b)      byte at address a + i bytes (i, b fixnums)
    (%tag x)                           low 3 bits, as a fixnum
    (%address x)                       x with its tag bits cleared: an address
    (%with-tag a t)                    address a, tag t (t is a constant fixnum)
    (%header kind count)               build a header word
    (%header? w) (%header-kind w) (%header-count w)     test; fixnum; fixnum
    (%word<? a b)                      unsigned comparison, test
    (%free-pointer) (%set-free-pointer! a)      the heap pointer
    (%stack-pointer)                   address of the top stack word; in a procedure that has made no
                                       non-tail call, that word is its return address
    (%static-start) (%static-end)      bounds of the static data (GC roots: walk it like the heap)
    (%syscall n a b c d e f)           Linux system call, all arguments and the result fixnums (integers)

## Duties of a back end

- **Known names.** The runtime is ordinary code in the same program. Back ends
  call these labels: `%trap` (3 args) when a check fails, `%gc` (1 arg: words
  needed beyond the reserve) when space is short, `main` at startup.
- **Startup.** Set globals `%heap-low`, `%heap-high` (addresses) to a first region
  (zeroed static memory, 1 MB), `%argv` to the address of the C `argc, argv...` words;
  stack pointer at `%heap-high`, heap pointer at `%heap-low`; call `main`; then
  call `%exit` with 0.
- **Space checks.** Between heap pointer and stack pointer there must always be
  `RESERVE` = 512 words. A back end checks before a stretch of code
  that allocates or pushes; a stretch must use less than half the reserve. If the check fails,
  save all live registers on the stack as an ordinary frame, call `%gc` with 0,
  restore, go on.
- **Frames.** A frame is `saved words..., return address (tag 100)` with the return
  address at the lowest address. All words are tagged values.
- **Arguments.** How arguments are passed is the back end's business; at least
  255 must be supported.
- **Debug table.** If the program uses the global `%code-table`, set it to a
  static vector with 3 elements per code address, in increasing address order:
  `code, info, slots`. For a procedure entry `slots` is `#f`; for a return
  address it is the list of names of the saved words, from the lowest address
  up. `info` is a vector `#(name source-params free-names source)`, shared by all entries of a procedure.
