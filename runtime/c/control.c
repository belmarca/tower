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
    size_t n = vm.retry_count & 0xFF, words = vm.retry_count >> 8;
    word arguments[REGISTER_ARGS] = { a1, a2, a3 };
    FRAME(n + 3, rt_restart);
    SAVED(1) = vm.retry_segment;
    SAVED(2) = FIX(n);
    SAVED(3) = self;
    for (size_t i = 0; i < n; i++)
        SAVED(4 + i) = i < REGISTER_ARGS ? arguments[i] : vm.more[i - REGISTER_ARGS];
    SAVE_REGISTERS();
    enter_runtime(&vm, words);
    LOAD_REGISTERS();
    if (__atomic_load_n(&vm.preempt, __ATOMIC_RELAXED) && vm.thread != FALSE && !vm.leaving) {
        __atomic_store_n(&vm.preempt, 0, __ATOMIC_RELAXED);
        JUMP0(rt_yield, NOTHING);                           /* our time is over; `self` may have moved */
    }
    RETURN(VOID);
}

SEGMENT(rt_restart)
{
    segment s = (segment)(uintptr_t)SAVED(1);
    size_t n = UNFIX(SAVED(2));
    word r[REGISTER_ARGS] = { 0 };
    self = SAVED(3);
    for (size_t i = 0; i < n; i++)
        *(i < REGISTER_ARGS ? &r[i] : &vm.more[i - REGISTER_ARGS]) = SAVED(4 + i);
    POP_FRAME(n + 3);
    JUMP3(s, self, r[0], r[1], r[2]);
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
    size_t words = vm.retry_count >> 8;
    FRAME(1, rt_return_again);
    SAVED(1) = a1;
    SAVE_REGISTERS();
    enter_runtime(&vm, words);
    LOAD_REGISTERS();
    RETURN(VOID);
}

/* Arguments of a procedure with a rest parameter. There is no test here: this
** fits in the reserve, and `s` begins with a test, which makes room for the
** next time. */
SEGMENT(rt_collect_rest)
{
    size_t n = vm.retry_count, argc = vm.argc;
    word r[REGISTER_ARGS] = { a1, a2, a3 }, rest = NIL;
    segment s = (segment)(uintptr_t)vm.retry_segment;
    for (size_t i = argc; i > n; i--)                       /* at most 255 pairs */
        CONS(rest, i <= REGISTER_ARGS ? r[i - 1] : MORE(i), rest);
    *(n < REGISTER_ARGS ? &r[n] : &MORE(n + 1)) = rest;
    JUMP3(s, self, r[0], r[1], r[2]);
}


/* ---- Failures --------------------------------------------------------------------- */

SEGMENT(rt_wrong_arguments)
{
    TRAP(self, intern("arity", 5, &vm), self, FIX(vm.argc));
}

#ifdef CHECK_HEAP
_Noreturn void space_error(const char *segment)
{
    fprintf(stderr, "%s: takes more space than the last test allowed for\n", segment);
    abort();
}
#endif

/* The library's %trap does not return. This frame is there for backtraces. */
SEGMENT(rt_after_trap)
{
    fatal("returned from %trap");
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
    word *sp = P->sp -= UNDERFLOW_WORDS;
    sp[0] = CODE(rt_underflow);
    SAVED(1) = continuation;
    SAVED(2) = FIX(offset);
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
        vm.sp = sp;
        push_underflow(&vm, k, to);
        sp = vm.sp;
    }
    sp -= to - from;
    memcpy(sp, image + from, (to - from) * sizeof(word));
    RETURN(a1);
}

/* Is the stack empty but for an underflow frame? Then it is already in the heap. */
static int already_captured(word *sp)
{
    return sp == vm.high - UNDERFLOW_WORDS && sp[0] == CODE(rt_underflow) && sp[2] == FIX(0)
        && OBJECT_FIELD(sp[1], 1) == vm.dynamic;
}

/* Move the stack to the heap. There must be room for it: see rt_call_cc. */
word capture(word **spp, word **hpp)
{
    word *sp = *spp, *hp = *hpp, k;
    if (already_captured(sp)) return sp[1];
    size_t n = vm.high - sp;
    if (n + 2 < LARGE_WORDS) {
        k = TAG_PTR(hp, TAG_OBJECT);
        hp += n + 2;
    } else
        k = TAG_PTR(allocate_large(&vm, n + 2), TAG_OBJECT);
    HEADER_OF(k) = HEADER(KIND_CONTINUATION, n + 1);
    OBJECT_FIELD(k, 1) = vm.dynamic;
    memcpy(STACK_IMAGE(k), sp, n * sizeof(word));
    vm.sp = vm.high;
    push_underflow(&vm, k, 0);
    *spp = vm.sp;
    *hpp = hp;
    return k;
}

DECLARE(rt_continue);

/* (call/cc f) */
SEGMENT(rt_call_cc)
{
    size_t n = vm.high - sp;
    if (n + 2 < LARGE_WORDS) POLL_MORE(rt_call_cc, 1, n + 8); else POLL(rt_call_cc, 1);
    word k = capture(&sp, &hp), procedure;
    OBJECT(procedure, KIND_CLOSURE, 2);
    INIT(2, 0, CODE(rt_continue));
    INIT(2, 1, k);
    if (UNLIKELY(!IS_CLOSURE(a1))) TRAP(FALSE, intern("call", 4, &vm), a1, FIX(1));
    ARGC(1);
    JUMP1(CODE_OF(a1), a1, procedure);
}

/* Calling a continuation: drop the stack, return into the captured one. */
SEGMENT(rt_continue)
{
    if (vm.argc != 1) FORWARD(rt_wrong_arguments);
    word k = CLOSURE_VAR(self, 0);
    vm.sp = vm.high;
    push_underflow(&vm, k, 0);
    sp = vm.sp;
    vm.dynamic = OBJECT_FIELD(k, 1);
    vm.leaving = 0;
    RETURN(a1);
}


/* ---- Apply ---------------------------------------------------------------------------- */

/* (apply f list) */
SEGMENT(rt_apply)
{
    word f = a1, l = a2, r[REGISTER_ARGS] = { 0 };
    size_t n = 0;
    if (UNLIKELY(!IS_CLOSURE(f))) TRAP(FALSE, intern("call", 4, &vm), f, FALSE);
    for (; IS_PAIR(l); l = CDR(l)) {
        if (n == MAX_ARGS) TRAP(FALSE, intern("apply", 5, &vm), f, a2);
        *(n < REGISTER_ARGS ? &r[n] : &vm.more[n - REGISTER_ARGS]) = CAR(l);
        n++;
    }
    if (l != NIL) TRAP(FALSE, intern("apply", 5, &vm), f, a2);
    ARGC(n);
    JUMP3(CODE_OF(f), f, r[0], r[1], r[2]);
}

CHECKED(rt_apply, 2)
CHECKED(rt_call_cc, 1)
