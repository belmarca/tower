# Roadmap

Status: `[ ]` to do, `[~]` in progress, `[x]` done.

## 1. Self-hosting core
- [x] Specifications
- [~] C seed interpreter
- [~] Standard library
- [~] Front end: expand, optimize, lower, type specialization
- [ ] C back end + `vm.h`
- [ ] C runtime: allocation, GC, call/cc, system calls
- [ ] Driver, Makefile, bootstrap to a fixed point (seed -> stage 1 -> stage 2 = stage 3)

## 2. Threads and multiple cores
- [ ] Runtime with per-processor regions, stop-the-world GC, preemption by a single test
- [ ] Green threads: spawn, yield, join, sleep, mutexes, condition variables, channels
- [ ] SMP: green threads scheduled over all cores, with work stealing; futures, parallel map
- [ ] Proof that it works: stress tests, speedup measurements
- [ ] Parallel GC

## 3. Introspection
- [ ] Backtraces with variable values, `describe`, source of procedures
- [ ] REPL, nested REPL on error, continue with a replacement value
- [ ] Incremental native compilation inside the REPL

## 4. Host interface (FFI)
- [ ] Call host code, not "C code": a neutral signature plus one body per target, for example
      `(define-host (hypot double double) double (c "hypot"))`; a JS target would add `(js "Math.hypot")`
- [ ] Inline host code, host types (opaque handles), callbacks from the host

## 5. R7RS-small
- [ ] syntax-rules, define-library/import, define-record-type, values, dynamic-wind, parameterize, guard,
      case-lambda, bytevectors, Unicode strings, ports, the rest
- [ ] Compliance test suite, section by section, with an honest table of what passes

## 6. Quality
- [ ] Benchmarks against C (and Gambit), results in `bench/RESULTS.md`
- [ ] Fuzzing: reader, compiler (differential between hosts), GC stress
- [ ] Documentation: README, design overview, how to add a back end

## Experiments to try
- [ ] Generational GC
- [ ] High-level assembly embedded in the language (`define-asm` with macros)

## Later (the design allows for it, the user asked not to build it yet)
- Other targets: JavaScript, x86-64 with our own assembler. The seam is docs/IR.md.
