/*
** runtime.h - what the parts of the runtime share
** ===============================================
**
**     heap.c      blocks, regions, garbage collection, stopping the world
**     control.c   retry, call/cc, returning into the heap, apply
**     system.c    strings, symbols, input/output, start-up
**
** Rules for everybody:
**
**  - Memory only moves in `enter_runtime` (heap.c). Before calling it, every
**    live value must be on the stack or in P->root[].
**  - Between entering and leaving a `blocking` section (heap.c), a processor
**    counts as stopped: it must not touch the heap at all.
*/
#ifndef RUNTIME_H
#define RUNTIME_H

#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include "vm.h"

/* ---- Heap ---- */

#ifndef BLOCK_BYTES                                     /* tests make it small, to collect often */
#define BLOCK_BYTES   ((size_t)1 << 20)                 /* a power of two */
#endif
#define BLOCK_WORDS   (BLOCK_BYTES / sizeof(word))
#define LARGE_WORDS   (BLOCK_WORDS / 8)                 /* objects from this size on get blocks of their own */

void  heap_init(void);
void  region_init(struct processor *P);                 /* give P its first region */

/* Make sure `words` can be allocated beyond the reserve, collect garbage if
** needed, let other processors stop us. Uses P->sp and P->hp. */
void  enter_runtime(struct processor *P, size_t words);

word *allocate_large(struct processor *P, size_t words);  /* may be called after enter_runtime; never moves anything */

void  begin_blocking(struct processor *P);
void  end_blocking(struct processor *P);

extern long gc_count;                                   /* collections so far */

void  add_root(word *place);                            /* a C variable holding a value */

/* Call f on every word that may hold a pointer, wherever it is. */
extern struct processor **processors;
extern int processor_count;

/* ---- Control ---- */

DECLARE(rt_underflow);
DECLARE(rt_restart);
void  push_underflow(struct processor *P, word continuation, size_t offset);

#define SAVE_REGISTERS()   (vm.sp = sp, vm.hp = hp)
#define LOAD_REGISTERS()   (sp = vm.sp, hp = vm.hp)

/* ---- System ---- */

word  intern(const char *bytes, size_t length, struct processor *P);     /* may allocate, within the reserve or in malloc memory */
_Noreturn void fatal(const char *message);

#define UNDERFLOW_WORDS  3                              /* size of an underflow frame */

#endif
