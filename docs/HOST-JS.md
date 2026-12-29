# JavaScript as a host

**Language: Tower Scheme and core.** For programs compiled to WebAssembly, which run inside a JavaScript engine. Numbers, strings, bytes and errors work; objects, promises, callbacks and `(tower js)` are still [a design](#the-design-of-the-rest).

Tower already has an interface to the language of its host: [HOST.md](HOST.md). A body is tagged with its target, `(c "hypot")`, and nothing else in the forms is about C. So JavaScript gets no interface of its own. It gets a tag, `js`,
and what we know about types and errors stays true.

## What works

```scheme
(import (scheme base) (scheme write) (tower host))
(define-host (hypot (x double) (y double)) double (c "hypot") (js "Math.hypot"))        ; one signature, a body for each target
(define-host (shout (s string)) string (js "s.toUpperCase() + '!'"))                     ; an expression
(define-host (fill! (b buffer) (v uint8)) void (js "b.fill(v);"))                        ; statements
(define-host-constant pi double (js "Math.PI"))
(write (list (hypot 3 4) (shout "hi") pi))                                               ; (5.0 "HI!" 3.141592653589793)
```

    bin/tower --wasm prog.scm            # prog.wasm and prog.js
    node runtime/wasm/tower.js prog.wasm

**The body** is read like this. A dotted name is applied to the parameters: so `(js "Date.now")` with none is a call, too. One that begins with a parameter, like `s.length`, is an expression, as in C the name of a parameter is that parameter. A text with `;` or the word `return` is statements. All else is an expression. The text of a constant is an expression.
In expressions and statements the parameters are variables of the same names, which must be names in JavaScript. A `(wasm "...")` body, if there is one, is preferred: it needs no JavaScript.

| Type | In JavaScript | |
|:--|:--|:--|
| `int unsigned int8` ... `uint32`, `size ssize` | number | an argument is checked before the call, as for C; a result must be a whole number in range |
| `long int64 uint64` | BigInt | a result must fit in a fixnum |
| `double float` | number | |
| `bool` | boolean | `#f` is `false`, all else `true`; a result must be a boolean |
| `char char32` | string of one character | |
| `string` | string | copied, from and to UTF-8; may hold `#\nul` |
| `bytes` | `Uint8Array` | **a copy**, for as long as JavaScript wants it |
| `buffer` | `Uint8Array` | a copy, copied back when the call is over, also if it threw |
| `(maybe string)`, `(maybe bytes)` | T or `null`; a result may be `undefined` | `#f` |
| `void` | | only for results |

**JavaScript never gets a view of our memory.** The collector moves objects, and memory can grow, which detaches all views.

**Errors.** An exception is an error in Scheme at the place of the call, with the procedure's name and the message: `boom: bang`. So is a result of the wrong type.

**Two files.** The compiler writes the bodies as ordinary functions into `prog.js`, next to `prog.wasm`; no `new Function`, which many pages forbid (Content-Security-Policy). `prog.wasm` imports them with the types of their parameters, from a module
whose name holds a hash of `prog.js`, so two files that do not belong together are refused at once. A program without `js` bodies writes no `.js`, imports nothing new, and still runs where there is no JavaScript. In node, deno and gjs the loader
finds `prog.js` next to `prog.wasm`. A page imports it and passes it:

```js
import * as js from "./prog.js";
const { status } = await tower("prog.wasm", { js });
```

## The design of the rest

A design of 29 December 2026.

```scheme
(define-host-type element (js "HTMLElement"))
(define-host (element-by-id (id string)) (maybe element) (js "document.getElementById(id)"))
(define-host (set-text! (e element) (text string)) void (js "e.textContent = text;"))
(define-host (on-click! (e element) (f (function () void))) void (js "e.addEventListener('click', f);"))

(define-host (fetch-text (url string)) (promise string)                                  ; the only new type
  (js "const r = await fetch(url);"
      "if (!r.ok) throw new Error(url + ': ' + r.status);"
      "return r.text();"))
```

**A second layer**, `(tower js)`, is a library for code that is known only at run time, a REPL, or exploring. It is written with the first.

```scheme
(import (tower js))
(define document (js-global "document"))
(js-ref document "title")                       ; => "My page"
(js-set! document "title" "Tower")
(js-call document "querySelector" "h1")         ; => #<js object>, or #f for null
(define add (js-function "(a, b) => a + b"))    ; from text: the page must allow that
(add 1 2)                                       ; => 3
```

An interface in the style of another system (Gambit's `##inline-host-expression`, say) can be written with `js-function` as a library, too, and is no part of this.

| Type | In JavaScript | |
|:--|:--|:--|
| `(function (T ...) T)` | a function | see *Being called* |
| a type of `define-host-type` | the object | opaque; the body, if it is a class, is checked with `instanceof` |
| `js` | anything | an opaque object, for the second layer |

## Objects, and who releases them

- **An object of theirs that we hold** is a number for us, and a slot in a table for them. When our collector finds that nobody has the number any more, the slot is emptied, as `release` is called for C. `(host-release! x)` does it now.
  The same object gets the same slot, so `eq?` works.
- **A procedure of ours that they hold** is kept until JavaScript drops the function (`FinalizationRegistry`), or `host-release!`.
- A cycle through both sides is never found. This is so for all pairs of collectors; the manual must say it.

## Being called

- **During a call**, as by `array.sort(f)`: it runs at once, and may do anything but wait.
- **Later**, as by an event: a new thread of Tower runs the procedure, and JavaScript gets a promise if the result is not `void`.

## Waiting

A result of type `(promise T)` makes the *thread* wait, not the program: `(fetch-text url)` returns the string. `(parallel (fetch-text a) (fetch-text b))` loads both at once. So there is no `async` in Scheme, and no function has a colour.

## More about errors

A promise that is rejected is an error at the place of the call, too. `(js-error-object e)` is what was thrown. An error in a procedure of ours that JavaScript has called is thrown there.

## Order

1. Numbers, strings, `bytes`, `buffer`, errors (built). 2. Objects, with release. 3. `(promise T)`. 4. `function`. 5. `(tower js)`.

## Open

- Several values at once, as for a structure: arrays and plain objects as lists, or `define-host-struct`, whose `js` body would give `{ x, y }`?
- Does `prog.js` contain the loader, so that one `import` is enough for a page?
