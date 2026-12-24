/*
** control.c - segments that manipulate the stack
** ==============================================
**
** Retrying after a failed space test, continuations, apply.
*/
#include "runtime.h"

/* ---- Retry --------------------------------------------------------------------- */

/*
** A segment whose space test failed comes here with its arguments still in the
** registers. We push them as a frame that starts the segment again, then let
** the runtime do its work: collect garbage, let another thread run... The
** segment address is a multiple of 16, hence a valid fixnum.
**
**     [CODE(rt_restart)] [segment] [n] [self] [argument 1] ... [argument n]
*/
SEGMENT(rt_retry)
{
    size_t n = RETRY_ARGS(P->retry_count), words = RETRY_WORDS(P->retry_count);
    word arguments[REGISTER_ARGS] = { a1, a2, a3, a4, a5, a6, a7, a8 };
    FRAME(n + 3, rt_restart);
    SAVED(1) = P->retry_segment;
    SAVED(2) = FIX(n);
    SAVED(3) = RETRY_SELF(P->retry_count) ? self : FALSE;
    for (size_t i = 0; i < n; i++)
        SAVED(4 + i) = i < REGISTER_ARGS ? arguments[i] : P->more[i - REGISTER_ARGS];
    SAVE_REGISTERS();
    enter_runtime(P, words);
    LOAD_REGISTERS();
    RETURN(VOID);
}

SEGMENT(rt_restart)
{
    segment s = (segment)(uintptr_t)SAVED(1);
    size_t n = UNFIX(SAVED(2));
    word r[REGISTER_ARGS] = { 0 };
    self = SAVED(3);
    for (size_t i = 0; i < n; i++)
        *(i < REGISTER_ARGS ? &r[i] : &P->more[i - REGISTER_ARGS]) = SAVED(4 + i);
    POP_FRAME(n + 3);
    JUMP8(s, self, r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7]);
}

/* The same for a segment that was being returned to: return again. */
SEGMENT(rt_return_again)
{
    a1 = SAVED(1);
    POP_FRAME(1);
    RETURN(a1);
}

SEGMENT(rt_retry_return)
{
    FRAME(1, rt_return_again);
    SAVED(1) = a1;
    SAVE_REGISTERS();
    enter_runtime(P, 0);
    LOAD_REGISTERS();
    RETURN(VOID);
}

/* The space test comes again after the runtime made room, so arguments of a
** procedure with a rest parameter are collected only once there is space. */
SEGMENT(rt_collect_rest)
{
    size_t n = P->retry_count, argc = P->argc;
    word r[REGISTER_ARGS] = { a1, a2, a3, a4, a5, a6, a7, a8 }, rest = NIL;
    segment s = (segment)(uintptr_t)P->retry_segment;
    for (size_t i = argc; i > n; i--)                       /* at most 255 pairs: within the reserve */
        CONS(rest, i <= REGISTER_ARGS ? r[i - 1] : MORE(i), rest);
    *(n < REGISTER_ARGS ? &r[n] : &MORE(n + 1)) = rest;
    JUMP8(s, self, r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7]);
}


/* ---- Failures --------------------------------------------------------------------- */

SEGMENT(rt_wrong_arguments)
{
    TRAP(self, intern("arity", 5, P), self, FIX(P->argc));
}

/* If %trap returns, its value is the value of the procedure that failed. */
SEGMENT(rt_after_trap)
{
    POP_FRAME(1);
    RETURN(a1);
}


/* ---- Continuations ------------------------------------------------------------------- */

/*
** A continuation is an object holding a copy of the stack. To capture, we
** *move* the stack to the heap, and leave an underflow frame in its place:
**
**     [CODE(rt_underflow)] [continuation] [offset]
**
** Returning into it copies back the frames found at that offset in the
** continuation, a few at a time. Therefore capturing twice does not copy
** twice, and the cost of a thread switch does not depend on stack depth.
**
**     continuation: [header] [dynamic state] [stack word]...
*/
#define STACK_IMAGE(k)    (&OBJECT_FIELD(k, 2))
#define IMAGE_WORDS(k)    (COUNT_OF(k) - 1)

void push_underflow(struct processor *P, word continuation, size_t offset)
{
    word *sp = P->sp;
    FRAME(2, rt_underflow);
    SAVED(1) = continuation;
    SAVED(2) = FIX(offset);
    P->sp = sp;
}

SEGMENT(rt_underflow)
{
    word k = SAVED(1), *image = STACK_IMAGE(k);
    size_t from = UNFIX(SAVED(2)), end = IMAGE_WORDS(k), to = from + 1;
    POP_FRAME(2);
    /* Whole frames only: a frame ends where the next return address is. */
    while (to < end && (to - from < 32 || TAG_OF(image[to]) != TAG_CODE)) to++;
    while (to < end && TAG_OF(image[to]) != TAG_CODE) to++;
    if (to < end) {
        P->sp = sp;
        push_underflow(P, k, to);
        sp = P->sp;
    }
    sp -= to - from;
    memcpy(sp, image + from, (to - from) * sizeof(word));
    RETURN(a1);
}

/* Is the stack empty but for an underflow frame? Then it is already in the heap. */
static int already_captured(struct processor *P, word *sp)
{
    return sp == P->high - UNDERFLOW_WORDS && sp[0] == CODE(rt_underflow) && sp[2] == FIX(0)
        && OBJECT_FIELD(sp[1], 1) == P->dynamic;
}

/* Move the stack to the heap. There must be room for it: see rt_call_cc. */
static word capture(struct processor *P, word **spp, word **hpp)
{
    word *sp = *spp, *hp = *hpp, k;
    if (already_captured(P, sp)) return sp[1];
    size_t n = P->high - sp;
    if (n + 2 < LARGE_WORDS) {
        k = TAG_PTR(hp, TAG_OBJECT);
        hp += n + 2;
    } else
        k = TAG_PTR(allocate_large(P, n + 2), TAG_OBJECT);
    HEADER_OF(k) = HEADER(KIND_CONTINUATION, n + 1);
    OBJECT_FIELD(k, 1) = P->dynamic;
    memcpy(STACK_IMAGE(k), sp, n * sizeof(word));
    P->sp = P->high;
    push_underflow(P, k, 0);
    *spp = P->sp;
    *hpp = hp;
    return k;
}

DECLARE(rt_continue);

/* (call/cc f) */
SEGMENT(rt_call_cc)
{
    size_t n = P->high - sp;
    if (n + 2 < LARGE_WORDS) POLL_MORE(rt_call_cc, 1, n + 8); else POLL(rt_call_cc, 1);
    word k = capture(P, &sp, &hp), procedure;
    OBJECT(procedure, KIND_CLOSURE, 2);
    INIT(2, 0, CODE(rt_continue));
    INIT(2, 1, k);
    if (UNLIKELY(!IS_CLOSURE(a1))) TRAP(FALSE, intern("call", 4, P), a1, FIX(1));
    ARGC(1);
    JUMP1(CODE_OF(a1), a1, procedure);
}

/* Calling a continuation: drop the stack, return into the captured one. */
SEGMENT(rt_continue)
{
    if (P->argc != 1) FORWARD(rt_wrong_arguments);
    word k = CLOSURE_VAR(self, 0);
    P->sp = P->high;
    push_underflow(P, k, 0);
    sp = P->sp;
    P->dynamic = OBJECT_FIELD(k, 1);
    RETURN(a1);
}


/* ---- Apply ---------------------------------------------------------------------------- */

/* (apply f list) */
SEGMENT(rt_apply)
{
    word f = a1, l = a2, r[REGISTER_ARGS] = { 0 };
    size_t n = 0;
    if (UNLIKELY(!IS_CLOSURE(f))) TRAP(FALSE, intern("call", 4, P), f, FALSE);
    for (; IS_PAIR(l); l = CDR(l)) {
        if (n == MAX_ARGS) TRAP(FALSE, intern("apply", 5, P), f, a2);
        *(n < REGISTER_ARGS ? &r[n] : &P->more[n - REGISTER_ARGS]) = CAR(l);
        n++;
    }
    if (l != NIL) TRAP(FALSE, intern("apply", 5, P), f, a2);
    ARGC(n);
    JUMP8(CODE_OF(f), f, r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7]);
}

CHECKED(rt_apply, 2)
CHECKED(rt_call_cc, 1)
