/*
** hostcall.h - calling host code
** ==============================
**
** What the C back end puts around calls to host functions (src/host-c.scm), and
** what the runtime knows about them. There are two sorts of calls.
**
** A *direct* call is an expression inside a segment. Nothing can happen during
** the call: memory does not move, no other thread runs on this processor.
**
** The others are segments of their own, and are represented by a `host_call` on
** the C stack: those that block, during which other processors may collect
** garbage, and those that call back.
*/
#ifndef HOSTCALL_H
#define HOSTCALL_H

#include <math.h>
#include <setjmp.h>
#include <stdbool.h>
#include "host.h"
#include "vm.h"

/* ---- Host calls in progress ------------------------------------------------------ */

/*
** During a host call the C stack of the processor is in use:
**
**     segments | host function | callback: segments | host function | ...
**
** A callback is a C function that runs segments as a C function call. The last
** one, rt_callback_end, returns to C instead of jumping to the next.
**
** Each callback has a number, its *level* (0 outside of callbacks). Continuations
** remember the level they were captured at. To go to a continuation of an
** outer level we must abandon the host functions in between: that is an *escape*.
**
** When a thread has to wait inside a callback, its host call is *parked*: the
** processor leaves the C stack as it is, and runs other threads on another one.
** Only this processor can continue the thread, as C code may rely on being always
** run by the same OS thread.
*/
struct host_call {
    struct host_call *previous;             /* the calls below on the C stack */
    const char *procedure;                  /* identifies the function called */
    const char *calling;                    /* the same with its position, for vm.calling */
    word *value;                            /* its arguments: roots */
    int count;
    int flags;
    int depth;                              /* how many calls are below */
    int blocked;                            /* the processor counts as stopped (begin_blocking) */
    word level;                             /* of the callback in progress, or 0 */
    word *passed;                           /* arguments of the callback: roots */
    const int *passed_count;
    word escape, escape_value;              /* escape: a continuation to go to, or 0 */
    struct processor *processor;
    word thread;                            /* while it waits: the thread */
    struct c_stack *stack;                  /* where to go to continue it */
    struct host_call *next_parked, **parked_at;
    struct host_call *next_ready;
    jmp_buf back;                           /* where to go to abandon the host function */
};

#define HOST_BLOCKS      1                  /* flags */
#define HOST_CALLS_BACK  2

/* The level of the code that is running. */
#define CURRENT_LEVEL  (vm.host ? vm.host->level : 0)

void  host_begin(struct host_call *h, const char *procedure, word *value, int count, int flags);
word  host_end(struct host_call *h, word result);
void  host_go(struct host_call *h);         /* before calling the host function */
void  host_back(struct host_call *h);       /* after */

/*
** Bytes that must not move during a call. Large strings and constants never do;
** others are copied, and if `writes`, copied back in the end.
*/
struct host_pin { unsigned char *at; size_t length; int copied; };
struct host_pin host_pin(word string);      /* or #f */
void  host_unpin(struct host_pin *pin, word string, int writes);

/* Space tests done before a call mean nothing after it: there may be a new region. See CHECK_SPACE. */
#ifdef CHECK_HEAP
# define HOST_FORGET_TEST()  ((void)(vm.untouched = 0))
#else
# define HOST_FORGET_TEST()  ((void)0)
#endif
/* For C functions that allocate like segments. */
#define HOST_REGISTERS()     word *sp = vm.sp, *hp = vm.hp; (void)sp; HOST_FORGET_TEST()

/* What a segment does with a call: UNBOUND instead of a value says that it failed, or that we are escaping. */
#define HOST_SEGMENT(call)                                                \
    do {                                                                  \
        vm.sp = sp, vm.hp = hp;                                           \
        word r_ = (call);                                                 \
        sp = vm.sp, hp = vm.hp;                                           \
        HOST_FORGET_TEST();                                               \
        if (UNLIKELY(r_ == UNBOUND)) FORWARD(rt_host_failed);             \
        RETURN(r_);                                                       \
    } while (0)
DECLARE(rt_host_failed);
word  host_fail(word op, word value, word where);      /* have it call %trap; returns UNBOUND */

/*
** Before each call of a host function: if it crashes, we can say which one it was. We cannot
** know if it has returned before the crash; but if what follows crashes, it is most likely
** because of what it did.
*/
#define HOST_CALLING(name)  ((void)(vm.calling = (name)))
void  host_watch(word ports);               /* be prepared for crashes */
void  host_start_processor(void);           /* the same, by each other processor */

/* Each call that calls back takes some of the C stack. */
#define HOST_DEPTH     1000
#define HOST_DEPTH_OK  (!vm.host || vm.host->depth < HOST_DEPTH)


/* ---- Conversions -------------------------------------------------------------------- */

/* IS_: is w acceptable? Then AS_ converts it to C. */
#define HOST_IS_INT(w, low, high)   (IS_FIXNUM(w) && UNFIX(w) >= (low) && UNFIX(w) <= (high))
#define HOST_IS_DOUBLE(w)           (LIKELY(IS_FLONUM_WORD(w)) || rt_both_numbers(w, w))
#define HOST_IS_CHAR(w, high)       (IS_CHAR(w) && CHAR_CODE(w) <= (high))
#define HOST_IS_STRING(w)           (IS_STRING(w) && !memchr(STRING_BYTES(w), 0, STRING_LENGTH(w)))

static inline double host_double(word w) { return IS_FIXNUM(w) ? (double)UNFIX(w) : flonum_value(w); }
static inline void *host_bytes_of(word w)   { return w == FALSE ? NULL : STRING_BYTES(w); }
static inline size_t host_length_of(word w) { return w == FALSE ? 0 : STRING_LENGTH(w); }

/*
** Host values: records with one field, the address (which is 0 once the value
** has been released). What tells their types from those of ordinary records is
** that a type is itself a record of type #t. See lib/host.scm.
*/
#define HOST_ADDRESS(w)  ((void *)(uintptr_t)UNFIX(__atomic_load_n(&RECORD_REF(w, 1), __ATOMIC_ACQUIRE)))

#define HOST_TYPES 256
extern word host_type[HOST_TYPES];          /* type descriptors, numbered by the compiler */
#define HOST_POINTER_TYPE 0                 /* `pointer`: accepts all of them */
extern word host_export[];                  /* procedures that C can call */
void  host_set_type(int i, word descriptor);
void  host_set_export(int i, word procedure);
#ifdef FOR_MODULE
# define host_set_type(i, descriptor)   host_set_type(HOST_TYPE_NUMBER(i), descriptor)
# define host_set_export(i, procedure)  host_set_export(first_host_export + (i), procedure)
#endif

static inline int host_is(word w, int type)
{
    if (!IS_RECORD(w)) return 0;
    word t = RECORD_TYPE(w);
    if (type != HOST_POINTER_TYPE ? t != host_type[HOST_TYPE_NUMBER(type)] : !IS_RECORD(t) || RECORD_TYPE(t) != TRUE) return 0;
    return HOST_ADDRESS(w) != NULL;
}
static inline void *host_address(word w) { return w == FALSE ? NULL : HOST_ADDRESS(w); }

/* C now owns what w points to: w becomes a released value. */
static inline void *host_consume(word w)
{
    return w == FALSE ? NULL : (void *)(uintptr_t)UNFIX(__atomic_exchange_n(&RECORD_REF(w, 1), 0, __ATOMIC_ACQ_REL));
}

/* When the collector finds that w is no longer used, call `release` with its address. */
void  host_manage(word w, void (*release)(void *));

#define HOST_WORDS  3                       /* size of a host value */
#define HOST_VALUE(p, type)      /* there is space for it at hp */        \
    __extension__({                                                       \
        word p_ = FIX((uintptr_t)(p)), v_;                                \
        OBJECT(v_, KIND_RECORD, 2);                                       \
        INIT(v_, 0, host_type[HOST_TYPE_NUMBER(type)]); INIT(v_, 1, p_);  \
        v_; })

/* A new string, wherever the bytes are. May collect garbage: vm.sp and vm.hp must be right. */
word  host_new_string(const void *bytes, size_t length);
word  host_take_string(const void *bytes, size_t length, int owned);    /* if owned, free them */


/* ---- For the runtime ------------------------------------------------------------------- */

DECLARE(rt_continue);
word  host_wait(void);                      /* park the last host call; returns when its thread can go on: that thread */
void  host_continue(struct host_call *h);   /* go to its C stack; returns when somebody needs this one */
void  host_visit_roots(void (*visit)(word *));
void  host_values_survive(word (*survivor)(word));    /* at the end of a collection */
void  host_release_values(void);                      /* after it */
size_t host_values_managed(void);                     /* how many will be released some day; for GENERATIONAL */

#endif
