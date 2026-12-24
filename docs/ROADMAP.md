# Roadmap

Status: `[ ]` to do, `[~]` in progress, `[x]` done.

## 1. Self-hosting core
- [x] Specifications
- [~] C seed interpreter
- [~] Standard library
- [~] Front end: expand, optimize, lower, type specialization
- [ ] C back end + `vm.h`
- [ ] Low-level runtime in the language: allocation, GC, call/cc, system calls
- [ ] Driver, Makefile, bootstrap to a fixed point (seed -> stage 1 -> stage 2 = stage 3)

## 2. Targets
- [ ] x86-64: own assembler, direct ELF output (no gcc, as or ld)
- [ ] JavaScript
- [ ] Diverse double-compilation: seed, Gambit, C, x86-64 and JS hosts must all produce identical bytes

## 3. Introspection
- [ ] Backtraces with variable values, `describe`, source of procedures
- [ ] REPL, nested REPL on error, continue with a replacement value
- [ ] Incremental native compilation inside the REPL

## 4. R7RS-small
- [ ] syntax-rules, define-library/import, define-record-type, values, dynamic-wind, parameterize, guard,
      case-lambda, bytevectors, Unicode strings, ports, the rest
- [ ] Compliance test suite, section by section, with an honest table of what passes

## 5. Quality
- [ ] Benchmarks against C (and Gambit), results in `bench/RESULTS.md`
- [ ] Fuzzing: reader, compiler (differential between hosts), GC stress
- [ ] Documentation: README, design overview, how to add a back end

## Experiments to try
- [ ] Generational GC
- [ ] High-level assembly embedded in the language (`define-asm` with macros)
