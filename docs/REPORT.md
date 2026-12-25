# Report, 25 December 2026

For the owner, on coming back. First version 11:30, kept up to date with every merge: if the tokens run out, this is what was true at the last one.

## In main
Everything here has passed the full check (all suites, the same compiler run by Gambit, Chibi's R7RS tests, planted errors).
- Expander with sets of scopes, SRFIs, library compiled once and only what a program uses linked in.
- Loops with rare slow cases: 0.8% fewer instructions in the 12 real programs, 1.7% fewer in 12 of ecraven's. `write`, `display`, `number->string` 20 to 30 times cheaper.
- Errors name the line. Collections when twice as much has been allocated as was alive.

## Read and accepted, not in main yet
| Branch | What it brings | What is missing |
|---|---|---|
| `next` | the 12 real programs need 15% fewer instructions (short strings, ports, `equal?`); R7RS messages; unused constants stay out | two tests of the debugger |
| `escapes` | leaving a loop with `call/cc` 420 -> 133 instructions (Chez 528, Gambit 672), capture 246 -> 171 (Chez 217) | full check; cheaper `guard` is being built |
| `lazy-tests` | fewer tests for space and interrupts | thread tests, after a lost wake-up was found and repaired |

## For you to decide
- Hints and unsafe programs, generations as a build option, arenas: being measured (branches `hints`, `collector`).
- Type checks ahead of time or not at all (question 19 of the ROADMAP): counts on real programs are being made.
- The notation for C in infix (branch `infix`, docs/INFIX.md): a draft, waiting for your taste.

## To know
- Gambit 4.9.7-86: `gsc -exe` compiles this wrongly, `gsi` is right:
  `(define (g l) (values (list 1) l)) (define (f x) (let-values (((a b) (g x))) (cons a b))) (display (f 2))`
