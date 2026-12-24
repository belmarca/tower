/*
** vm.h - the instructions our compiler emits
** ==========================================
**
** A compiled program is a list of labelled blocks of these instructions.
** Before including this file, define the two tables explained in inspect.h.
**
** Registers    r1 r2 r3 r4   arguments
**              argc          how many arguments were passed (a C integer)
**              self          the closure being called
**              val           the result of a call
**              pc            the last procedure entered or returned to
** Stack        PUSH / POP    whatever must survive a call
**
** The C stack is never used for calls, so recursion is limited only by
** STACK_WORDS and tail calls use no space at all.
*/
#ifndef VM_H
#define VM_H

#include "inspect.h"

#define STACK_WORDS  ((size_t)1 << 24)         /* 128 MB */
#define HEAP_WORDS   ((size_t)1 << 27)         /* 1 GB, no GC yet */

/* Report an error, with a backtrace. */
#define ERROR(message, culprit)  runtime_error(message, culprit, stack, sp, pc)


/* ---- Program structure ------------------------------------------------- */

/* Set up the machine, then enter the procedure `start`. */
#define PROGRAM                                                         \
    int main(void)                                                      \
    {                                                                   \
        word r1 = VOID, r2 = VOID, r3 = VOID, r4 = VOID;                \
        word self = VOID, val = VOID;                                   \
        int argc = 0;                                                   \
        sword pc = L_start;                                             \
        word *stack = malloc(STACK_WORDS * sizeof(word));               \
        word *heap  = malloc(HEAP_WORDS  * sizeof(word));               \
        if (!stack || !heap) { fputs("no memory\n", stderr); exit(70); } \
        word *sp = stack, *stack_end = stack + STACK_WORDS;             \
        word *hp = heap,  *heap_end  = heap  + HEAP_WORDS;              \
        (void)r1; (void)r2; (void)r3; (void)r4; (void)self;             \
    dispatch:                                                           \
        switch (pc) {

#define END_PROGRAM                                                     \
        default: ERROR("jump to an unknown label", FIX(pc));            \
        }                                                               \
    }

/*
** A procedure has two entrances. Calls through a value arrive at the `case`
** and have their argument count checked. Calls the compiler has already
** checked jump straight to the C label, after the test.
*/
#define PROCEDURE(label, n)                                             \
        case L_##label:                                                 \
            if (argc != (n))                                            \
                ERROR("wrong number of arguments", FIX(argc));          \
        label:

/* Where a call returns to. Only reached through a value. */
#define RETURN_POINT(label)  case L_##label:

/* A branch target inside a procedure. */
#define BLOCK(label)         label:


/* ---- Jumps and calls --------------------------------------------------- */

#define CODE(label)       SHIFT_IN(L_##label, TAG_CODE)     /* label -> value */
#define JUMP_VALUE(code)  do { pc = SHIFT_OUT(code); goto dispatch; } while (0)

#define JUMP(label)               goto label
#define JUMP_IF_FALSE(x, label)   do { if ((x) == FALSE) goto label; } while (0)

/* Call any value. f is read before the push: it may itself be a stack slot. */
#define CALL(f, n, back) \
    do { self = (f); PUSH(CODE(back)); ENTER_SELF(n); } while (0)

/* Same without a push: the caller's return address is already on the stack. */
#define TAIL_CALL(f, n) \
    do { self = (f); ENTER_SELF(n); } while (0)

#define ENTER_SELF(n)                                                   \
    do {                                                                \
        if (!HAS_KIND(self, KIND_CLOSURE)) ERROR("not a procedure", self); \
        argc = (n);                                                     \
        JUMP_VALUE(CLOSURE_CODE(self));                                 \
    } while (0)

/* Jump to a procedure that can never be redefined, e.g. a local loop. */
#define CALL_KNOWN(label, back) \
    do { PUSH(CODE(back)); TAIL_CALL_KNOWN(label); } while (0)
#define TAIL_CALL_KNOWN(label) \
    do { pc = L_##label; goto label; } while (0)

#define RETURN(x)  do { val = (x); sp--; JUMP_VALUE(*sp); } while (0)
#define HALT       return 0


/* ---- Global variables -------------------------------------------------- */

/* Always looked up when used, so redefining one affects existing callers. */
#define GLOBAL(name)  (globals[G_##name])


/* ---- Stack ------------------------------------------------------------- */

/* x is read before sp moves, so PUSH(STACK(0)) duplicates the top. */
#define PUSH(x)                                                         \
    do {                                                                \
        word pushed_ = (x);                                             \
        if (sp == stack_end) ERROR("stack overflow", VOID);             \
        *sp++ = pushed_;                                                \
    } while (0)
#define POP(reg)  ((reg) = *--sp)
#define STACK(i)  (sp[-1 - (i)])               /* STACK(0) is the top */


/* ---- Allocation -------------------------------------------------------- */

/* Reserve n words and point p at them. A GC would run here. */
#define ALLOC(p, n)                                                     \
    do {                                                                \
        if ((size_t)(heap_end - hp) < (size_t)(n)) ERROR("heap full", VOID); \
        (p) = hp;                                                       \
        hp += (n);                                                      \
    } while (0)

/* The fields are filled in before dst changes, so dst may also be an operand. */
#define CONS(dst, a, d)                                                 \
    do {                                                                \
        word *new_;                                                     \
        ALLOC(new_, PAIR_WORDS);                                        \
        new_[0] = (a);                                                  \
        new_[1] = (d);                                                  \
        (dst) = TAG_PTR(new_, TAG_PAIR);                                \
    } while (0)

/* Closures with no free variables, and with one. */
#define CLOSURE_0(dst, label)                                           \
    do {                                                                \
        word *new_;                                                     \
        ALLOC(new_, 2);                                                 \
        new_[0] = HEADER(KIND_CLOSURE, 1);                              \
        new_[1] = CODE(label);                                          \
        (dst) = TAG_PTR(new_, TAG_OBJECT);                              \
    } while (0)

#define CLOSURE_1(dst, label, var0)                                     \
    do {                                                                \
        word *new_;                                                     \
        ALLOC(new_, 3);                                                 \
        new_[0] = HEADER(KIND_CLOSURE, 2);                              \
        new_[1] = CODE(label);                                          \
        new_[2] = (var0);                                               \
        (dst) = TAG_PTR(new_, TAG_OBJECT);                              \
    } while (0)


/* ---- Checked operations ------------------------------------------------ */

#define CHECK(x, tag, message) \
    do { if (!HAS_TAG(x, tag)) ERROR(message, x); } while (0)

#define GET_CAR(dst, x)  do { CHECK(x, TAG_PAIR, "car: not a pair"); (dst) = CAR(x); } while (0)
#define GET_CDR(dst, x)  do { CHECK(x, TAG_PAIR, "cdr: not a pair"); (dst) = CDR(x); } while (0)

/*
** The fixnum tag is 000, so tagged fixnums add and subtract directly:
**     (a << 3) + (b << 3) == (a + b) << 3
**
** Overflow shows up in the sign bit. For a + b, it happened if a and b have
** the same sign but the result does not. For a - b, if a and b have different
** signs and the result's sign is not a's.
*/
#define SIGN_BIT(w)  ((w) >> 63)

#define ADD(dst, a, b)                                                  \
    do {                                                                \
        word a_ = (a), b_ = (b), sum_ = a_ + b_;                        \
        CHECK(a_, TAG_FIXNUM, "+: not a fixnum");                       \
        CHECK(b_, TAG_FIXNUM, "+: not a fixnum");                       \
        if (SIGN_BIT(~(a_ ^ b_) & (a_ ^ sum_))) ERROR("+: overflow", a_); \
        (dst) = sum_;                                                   \
    } while (0)

#define SUB(dst, a, b)                                                  \
    do {                                                                \
        word a_ = (a), b_ = (b), diff_ = a_ - b_;                       \
        CHECK(a_, TAG_FIXNUM, "-: not a fixnum");                       \
        CHECK(b_, TAG_FIXNUM, "-: not a fixnum");                       \
        if (SIGN_BIT((a_ ^ b_) & (a_ ^ diff_))) ERROR("-: overflow", a_); \
        (dst) = diff_;                                                  \
    } while (0)

#define NUM_EQ(dst, a, b)                                               \
    do {                                                                \
        word a_ = (a), b_ = (b);                                        \
        CHECK(a_, TAG_FIXNUM, "=: not a fixnum");                       \
        CHECK(b_, TAG_FIXNUM, "=: not a fixnum");                       \
        (dst) = BOOL(a_ == b_);                                         \
    } while (0)

#endif
