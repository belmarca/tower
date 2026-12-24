/*
** vm.h - the instructions the C back end emits
** ============================================
**
** Generated code is a set of *segments*: C functions that never return to
** their caller, but jump to the next segment with a guaranteed tail call. A
** procedure is one segment, plus one for each place a call returns to. The C
** stack stays empty; our own stack is at `sp`.
**
** The virtual machine's registers are the parameters of every segment, which
** GCC keeps in machine registers throughout:
**
**     P        the processor (the state of one OS thread, see struct processor)
**     sp       top of the stack, which grows down
**     hp       next free word of the heap, which grows up
**     self     the closure being called
**     a1..a8   arguments; a1 is also the value being returned.
**              Arguments beyond 8 are in P->more[].
*/
#ifndef VM_H
#define VM_H

#include "word.h"

#define LIKELY(c)    __builtin_expect(!!(c), 1)
#define UNLIKELY(c)  __builtin_expect(!!(c), 0)


/* ---- Processors --------------------------------------------------------- */

#define REGISTER_ARGS  8
#define MAX_ARGS       255

struct processor {
    word reserve;               /* see SPACE_OK */
    word argc;                  /* arguments passed to a procedure called through its closure */
    word dynamic;               /* dynamic state of the current thread */
    word more[MAX_ARGS];        /* arguments 9, 10... */
    /* What to retry, for the runtime: see POLL */
    word retry_segment, retry_count;
    /* The rest belongs to the runtime (runtime.c). */
    word *low, *high;           /* the region: heap and stack */
    word *sp, *hp;              /* saved while in the runtime */
    word thread;                /* the running green thread */
    int  id;
};


/* ---- Segments ------------------------------------------------------------ */

#define REGISTERS   struct processor *P, word *sp, word *hp, word self, \
                    word a1, word a2, word a3, word a4, word a5, word a6, word a7, word a8

/* preserve_none passes 12 arguments in registers on x86-64, all we need. */
#if defined(__x86_64__) && defined(__has_attribute)
# if __has_attribute(preserve_none)
#  define CONVENTION  __attribute__((preserve_none, aligned(16)))
# endif
#endif
#ifndef CONVENTION
# define CONVENTION   __attribute__((aligned(16)))
#endif

typedef CONVENTION word (*segment)(REGISTERS);
#define DECLARE(name)   CONVENTION word name(REGISTERS)
#define SEGMENT(name)   CONVENTION word name(REGISTERS)

/*
** Code addresses are multiples of 16, so there is room for the tag 100. As
** return addresses are the only words with this tag on the stack, the runtime
** can find the frames by looking at tags.
*/
#define CODE(name)      ((word)(uintptr_t)(name) + TAG_CODE)
#define SEGMENT_OF(c)   ((segment)(uintptr_t)((c) - TAG_CODE))

/* A register whose content does not matter: costs no instruction. */
static inline word any(void) { word x; __asm__("" : "=r"(x)); return x; }

#define GOTO  __attribute__((musttail)) return

/* Jump to a segment with n arguments. S is what to put in `self`. */
#define JUMP0(f, S)                       GOTO f(P, sp, hp, S, any(), any(), any(), any(), any(), any(), any(), any())
#define JUMP1(f, S, a)                    GOTO f(P, sp, hp, S, a, any(), any(), any(), any(), any(), any(), any())
#define JUMP2(f, S, a, b)                 GOTO f(P, sp, hp, S, a, b, any(), any(), any(), any(), any(), any())
#define JUMP3(f, S, a, b, c)              GOTO f(P, sp, hp, S, a, b, c, any(), any(), any(), any(), any())
#define JUMP4(f, S, a, b, c, d)           GOTO f(P, sp, hp, S, a, b, c, d, any(), any(), any(), any())
#define JUMP5(f, S, a, b, c, d, e)        GOTO f(P, sp, hp, S, a, b, c, d, e, any(), any(), any())
#define JUMP6(f, S, a, b, c, d, e, g)     GOTO f(P, sp, hp, S, a, b, c, d, e, g, any(), any())
#define JUMP7(f, S, a, b, c, d, e, g, h)  GOTO f(P, sp, hp, S, a, b, c, d, e, g, h, any())
#define JUMP8(f, S, a, b, c, d, e, g, h, i)  GOTO f(P, sp, hp, S, a, b, c, d, e, g, h, i)

/* Jump leaving all registers as they are. */
#define FORWARD(f)  GOTO f(P, sp, hp, self, a1, a2, a3, a4, a5, a6, a7, a8)

/* The i-th argument, i > 8, for the callee; and in the callee. */
#define MORE(i)     (P->more[(i) - REGISTER_ARGS - 1])

/* Call through a closure: the callee will check the number of arguments. */
#define CODE_OF(f)  SEGMENT_OF(CLOSURE_CODE(f))
#define ARGC(n)     (P->argc = (n))

/* Return: jump to the segment whose address is on top of the stack. */
#define RETURN(x)   JUMP1(SEGMENT_OF(sp[0]), any(), x)


/* ---- Frames --------------------------------------------------------------- */

/* A frame: the address to return to at sp[0], then n saved words. */
#define FRAME(n, back)   (sp -= (n) + 1, sp[0] = CODE(back))
#define SAVED(i)         (sp[i])                         /* i from 1 */
#define POP_FRAME(n)     (sp += (n) + 1)


/* ---- Space and interrupts ---------------------------------------------------- */

/*
** Heap and stack grow toward each other. This test, done on entry by every
** segment that allocates or pushes, and by every loop, makes sure there are
** RESERVE words between them. One test catches four things: the heap is full,
** the stack is full, the time slice of this green thread is over, another
** processor wants to collect garbage. In the last two cases, someone has set
** P->reserve to a huge value.
*/
#define RESERVE        1024                                /* words */
#define RESERVE_BYTES  ((word)RESERVE * sizeof(word))

#define SPACE_LEFT     ((word)((char *)sp - (char *)hp))
#define SPACE_OK       LIKELY((sword)SPACE_LEFT >= (sword)__atomic_load_n(&P->reserve, __ATOMIC_RELAXED))

DECLARE(rt_retry);              /* in runtime.c: do what is needed, then start `segment` again... */
DECLARE(rt_retry_return);       /* ... or return a1 again */

/*
** To start again, a segment needs its n arguments, and `self` only if it is
** WITH_SELF. Otherwise callers may leave garbage there: it must not be saved,
** as the collector would take it for a value.
*/
#define WITH_SELF  ((word)1 << 8)
#define RETRY_ARGS(count)   ((count) & 0xFF)
#define RETRY_SELF(count)   ((count) & WITH_SELF)
#define RETRY_WORDS(count)  ((count) >> 9)

#define POLL(name, n)                                                     \
    do {                                                                  \
        if (!SPACE_OK) {                                                  \
            P->retry_segment = (word)(uintptr_t)(name);                   \
            P->retry_count = (n);                                         \
            FORWARD(rt_retry);                                            \
        }                                                                 \
    } while (0)
#define POLL_RETURN()  do { if (!SPACE_OK) FORWARD(rt_retry_return); } while (0)

/* For the rare segment that may allocate more than the reserve allows for. */
#define POLL_MORE(name, n, words)                                         \
    do {                                                                  \
        if (UNLIKELY(SPACE_LEFT < RESERVE_BYTES + (words) * sizeof(word))) { \
            P->retry_segment = (word)(uintptr_t)(name);                   \
            P->retry_count = (n) | (word)(words) << 9;                    \
            FORWARD(rt_retry);                                            \
        }                                                                 \
    } while (0)


/* ---- Procedures ----------------------------------------------------------------- */

/*
** Each procedure has two entry points: `name`, for calls checked by the
** compiler, and `name_checked`, which closures point to.
*/
DECLARE(rt_wrong_arguments);
DECLARE(rt_collect_rest);

#define CHECKED(name, n)                                                  \
    SEGMENT(name##_checked) {                                             \
        if (UNLIKELY(P->argc != (n))) FORWARD(rt_wrong_arguments);        \
        FORWARD(name);                                                    \
    }

/* With a rest parameter, in addition to n required ones. */
#define CHECKED_REST(name, n)                                             \
    SEGMENT(name##_checked) {                                             \
        if (UNLIKELY(P->argc < (n))) FORWARD(rt_wrong_arguments);         \
        P->retry_segment = (word)(uintptr_t)(name);                       \
        P->retry_count = (n);                                             \
        FORWARD(rt_collect_rest);                                         \
    }


/* ---- Failures ---------------------------------------------------------------------- */

/*
** Call (%trap op a b). First push a frame that says in which procedure we are
** (its closure or description) so that it shows up in backtraces.
*/
DECLARE(f_trap);                /* %trap, in lib/errors.scm */
DECLARE(rt_after_trap);

#define TRAP(where, op, a, b)                                             \
    do {                                                                  \
        word a_ = (a), b_ = (b);                                          \
        FRAME(1, rt_after_trap);                                          \
        SAVED(1) = (where);                                               \
        JUMP3(f_trap, FALSE, op, a_, b_);                                 \
    } while (0)


/* ---- Allocation ---------------------------------------------------------------------- */

/* Space has been checked. The new object is at hp until hp moves. */
#define CONS(x, a, d) \
    (hp[0] = (a), hp[1] = (d), x = TAG_PTR(hp, TAG_PAIR), hp += 2)

#define OBJECT(x, kind, n)   /* the caller fills hp[-n]...hp[-1] */       \
    (hp[0] = HEADER(kind, n), x = TAG_PTR(hp, TAG_OBJECT), hp += (n) + 1)
#define INIT(n, i, v)        (hp[(i) - (n)] = (v))                      /* field i, from 0, of the last object */

/* A double as a value. It is boxed only if its exponent is extreme. */
#define FLO(d)                                                            \
    __extension__({                                                       \
        double d_ = (d); word w_ = flonum_encode(d_);                     \
        if (UNLIKELY(!IS_FLONUM_WORD(w_))) {                              \
            hp[0] = HEADER(KIND_FLONUM, 1);                               \
            memcpy(hp + 1, &d_, 8);                                       \
            w_ = TAG_PTR(hp, TAG_OBJECT);                                 \
            hp += 2;                                                      \
        }                                                                 \
        w_; })


/* ---- Stores ------------------------------------------------------------------------------ */

/*
** Every store into an object that may already be visible to others goes
** through here. A release store: whoever sees the pointer sees the object it
** points to fully initialized. (Free on x86.)
*/
#define STORE(place, v)  __atomic_store_n(&(place), (v), __ATOMIC_RELEASE)


/* ---- Generic arithmetic ------------------------------------------------------------------- */

/* Two fixnums are the case to be fast at. Otherwise both must be numbers. */
#define BOTH_FIXNUMS(a, b)  LIKELY((((a) | (b)) & TAG_MASK) == 0)

int rt_two_doubles(word a, word b, double *x, double *y);   /* false if one is not a number */

static inline int two_doubles(word a, word b, double *x, double *y)
{
    if (LIKELY(IS_FLONUM_WORD(a) && IS_FLONUM_WORD(b))) {
        *x = flonum_decode(a); *y = flonum_decode(b);
        return 1;
    }
    return rt_two_doubles(a, b, x, y);
}

/* The last argument is a statement, run if an operand is not a number or on
** overflow. (It is `...` because it may contain commas once expanded.) */
#define ARITHMETIC(x, a, b, OVERFLOWS, operator, ...)                     \
    do {                                                                  \
        word a_ = (a), b_ = (b), r_; int ok_;                             \
        if (BOTH_FIXNUMS(a_, b_)) ok_ = !OVERFLOWS(a_, b_, &r_);          \
        else {                                                            \
            double p_, q_;                                                \
            ok_ = two_doubles(a_, b_, &p_, &q_);                          \
            if (LIKELY(ok_)) r_ = FLO(p_ operator q_);                    \
        }                                                                 \
        if (UNLIKELY(!ok_)) __VA_ARGS__;                                  \
        x = r_;                                                           \
    } while (0)

#define ADD(x, a, b, fail)  ARITHMETIC(x, a, b, FIX_ADD_OVERFLOWS, +, fail)
#define SUB(x, a, b, fail)  ARITHMETIC(x, a, b, FIX_SUB_OVERFLOWS, -, fail)
#define MUL(x, a, b, fail)  ARITHMETIC(x, a, b, FIX_MUL_OVERFLOWS, *, fail)

/* Two operands known to be fixnums. */
#define FIX_OP(x, a, b, OVERFLOWS, fail) \
    do { word r_; if (UNLIKELY(OVERFLOWS(a, b, &r_))) fail; x = r_; } while (0)

/* Fixnums divide exactly or give a flonum. */
#define DIV(x, a, b, fail)                                                \
    do {                                                                  \
        word a_ = (a), b_ = (b), r_; int ok_ = 1;                         \
        if (BOTH_FIXNUMS(a_, b_)) {                                       \
            if (b_ == 0 || (a_ == FIX(FIX_MIN) && b_ == FIX(-1))) ok_ = 0; \
            else if ((sword)a_ % (sword)b_ == 0) r_ = FIX((sword)a_ / (sword)b_); \
            else r_ = FLO((double)UNFIX(a_) / (double)UNFIX(b_));         \
        } else {                                                          \
            double p_, q_;                                                \
            ok_ = two_doubles(a_, b_, &p_, &q_);                          \
            if (LIKELY(ok_)) r_ = FLO(p_ / q_);                           \
        }                                                                 \
        if (UNLIKELY(!ok_)) fail;                                         \
        x = r_;                                                           \
    } while (0)

/* Sets the C integer c to the result of the comparison. */
#define COMPARE(c, a, operator, b, fail)                                  \
    do {                                                                  \
        word a_ = (a), b_ = (b);                                          \
        if (BOTH_FIXNUMS(a_, b_)) c = (sword)a_ operator (sword)b_;       \
        else {                                                            \
            double p_, q_;                                                \
            if (UNLIKELY(!two_doubles(a_, b_, &p_, &q_))) fail;           \
            c = p_ operator q_;                                           \
        }                                                                 \
    } while (0)

/* What to blame when fixnum arithmetic fails: the size of the result? */
#define BLAME(op, overflow, a, b)  (BOTH_FIXNUMS(a, b) && (op) != (overflow) ? (overflow) : (op))


/* ---- Checked operations ---------------------------------------------------------------- */

#define FIX_QUOTIENT(a, b)    FIX((sword)(a) / (sword)(b))
#define FIX_REMAINDER(a, b)   ((word)((sword)(a) % (sword)(b)))
#define SHIFT_LEFT(a, n)      ((a) << UNFIX(n))
#define SHIFT_RIGHT(a, n)     ((word)((sword)(a) >> UNFIX(n)) & ~TAG_MASK)
#define SHIFT_OK(n)           ((n) <= FIX(60))                   /* unsigned: also rejects negative counts */
#define FLONUM_HIGH(d)        FIX(double_to_bits(d) >> 32)
#define FLONUM_LOW(d)         FIX(double_to_bits(d) & 0xFFFFFFFF)
#define MAKE_DOUBLE(h, l)     bits_to_double((word)UNFIX(h) << 32 | (word)UNFIX(l))
#define HALF_OK(n)            ((n) <= FIX(0xFFFFFFFF))
#define FITS_FIXNUM(d)        ((d) > -1152921504606846977.0 && (d) < 1152921504606846976.0)
#define BYTE_OK(b)            ((b) <= FIX(255) && IS_FIXNUM(b))
#define BYTE_AT(s, i)         (STRING_BYTES(s)[UNFIX(i)])
#define ELEMENT_AT(v, i)      (*(word *)((char *)&OBJECT_FIELD(v, 1) + (i)))    /* a fixnum is a byte offset */


/* ---- What the generated file provides ---------------------------------------------------------- */

/* Describes the segments: which procedure they belong to, what they save. */
struct code_info {
    segment code;
    word info;          /* #(name parameters captured source) */
    word saved;         /* list of names of the saved variables, or #f for an entry point */
};
extern const struct code_info code_table[];
extern const long code_table_size;

extern word data[];     /* static data: constants, symbols and with them the global variables */
extern const long data_size;
extern const word symbols[];
extern const long symbols_size;

DECLARE(f_main);

#endif
