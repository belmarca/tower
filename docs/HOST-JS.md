# JavaScript as a host: design

**Language: Tower Scheme and core.** A design of 29 December 2026; nothing of it is built. It is for programs compiled to WebAssembly, which run inside a JavaScript engine.

Tower already has an interface to the language of its host: [HOST.md](HOST.md). A body is tagged with its target, `(c "hypot")`, and nothing else in the forms is about C. So JavaScript gets no interface of its own. It gets a tag, `js`,
and what we know about types, errors, callbacks and release stays true.

## Two layers

**1. `define-host` with `js` bodies**: for whoever knows at compile time what to call. That is nearly everybody.

```scheme
(import (scheme base) (tower host))

(define-host (hypot (x double) (y double)) double (c "hypot") (js "Math.hypot"))        ; one signature, a body for each target
(define-host (now) double (js "Date.now() / 1000"))                                      ; an expression

(define-host-type element (js "HTMLElement"))
(define-host (element-by-id (id string)) (maybe element) (js "document.getElementById(id)"))
(define-host (set-text! (e element) (text string)) void (js "e.textContent = text;"))
(define-host (on-click! (e element) (f (function () void))) void (js "e.addEventListener('click', f);"))

(define-host (fetch-text (url string)) (promise string)                                  ; the only new type
  (js "const r = await fetch(url);"
      "if (!r.ok) throw new Error(url + ': ' + r.status);"
      "return r.text();"))
```

The parameters are JavaScript variables of the same names. There is no template language: no `@1@`, no names of our runtime inside of the text.

**2. `(tower js)`, a library on top**: for code that is known only at run time, a REPL, or exploring.

```scheme
(import (tower js))
(define document (js-global "document"))
(js-ref document "title")                       ; => "My page"
(js-set! document "title" "Tower")
(js-call document "querySelector" "h1")         ; => #<js object>, or #f for null
(define add (js-function "(a, b) => a + b"))    ; from text: the page must allow that, see below
(add 1 2)                                       ; => 3
```

It is written with the first layer. An interface in the style of another system (Gambit's `##inline-host-expression`, say) can be written with `js-function` as a library, too, and is no part of this.

## Values

The types say what is converted. Nothing depends on what a value happens to be, except in the second layer.

| Type | In JavaScript | |
|:--|:--|:--|
| `double`, `int32` ... | number | checked before the call, as for C |
| `int64`, `size` | BigInt; `size` a number | |
| `bool`, `char` | boolean, string of one character | |
| `string` | string | copied, from and to UTF-8 |
| `bytes` | `Uint8Array` | **a copy**, for as long as JavaScript wants it |
| `buffer` | `Uint8Array` | a copy, copied back when the call is over; with `(promise T)`, when that is settled |
| `(maybe T)` | T or `null`; `undefined` counts as `null` | `#f` |
| `(function (T ...) T)` | a function | see *Being called* |
| a type of `define-host-type` | the object | opaque; the body, if it is a class, is checked with `instanceof` |
| `js` | anything | an opaque object, for the second layer |

**JavaScript never gets a view of our memory.** The collector moves objects, and memory can grow, which detaches all views. For a call that is over before anything else can happen, `(unsafe-view bytes)` may avoid the copy
some day, if a measurement asks for it.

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

## Errors

An exception in JavaScript, or a promise that is rejected, is an error in Scheme at the place of the call: an error object with the message, and `(js-error-object e)` is what was thrown. An error in a procedure of ours that JavaScript has called is thrown
there. Numbers as `errno` belong to the operating system, and are those that the runtime uses everywhere.

## How

The bodies are known at compile time. So the compiler writes them as ordinary functions into `prog.js`, next to `prog.wasm`, which imports them with the types of their parameters: a call with two doubles copies nothing and encodes nothing.
It needs no `new Function`, which many pages forbid (Content-Security-Policy). Only `js-function` does. A program without `js` bodies imports nothing new, and still runs where there is no JavaScript.

## Order

1. Numbers, strings, `bytes`, `buffer`, errors. 2. Objects, with release. 3. `(promise T)`. 4. `function`. 5. `(tower js)`.

## Open

- Several values at once, as for a structure: arrays and plain objects as lists, or `define-host-struct`, whose `js` body would give `{ x, y }`?
- Does `prog.js` contain the loader, so that one `import` is enough for a page?
