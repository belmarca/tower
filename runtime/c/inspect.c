/*
** inspect.c - for debuggers: what is in a closure, in a stack
** ===========================================================
**
** The compiler writes a table (code_table) that says for each segment which
** procedure it belongs to and, if calls return to it, the names of the
** variables found in the frame. This costs nothing when programs run.
** lib/debug.scm makes backtraces and descriptions from it.
*/
#include "runtime.h"

static const struct code_info *find_code(word code)
{
    for (long i = 0; i < code_table_size; i++)
        if (CODE(code_table[i].code) == code) return &code_table[i];
    return find_module_code(code);
}

/*
** (%closure-parts f): #(info variable ...), the values of the variables that the
** procedure f has captured. info is #(name parameters captured position source),
** or for a continuation the symbol `continuation`, or #f if nothing is known.
*/
SEGMENT(rt_closure_parts)
{
    if (!IS_CLOSURE(a1)) TRAP(FALSE, intern("%closure-parts", 14, &vm), a1, FALSE);
    size_t n = COUNT_OF(a1);
    POLL_MORE(rt_closure_parts, 1, n + 1);
    word parts = TAG_PTR(hp, TAG_OBJECT);
    hp += n + 1;
    const struct code_info *c = find_code(CLOSURE_CODE(a1));
    HEADER_OF(parts) = HEADER(KIND_VECTOR, n);
    VECTOR_REF(parts, 0) = c ? c->info : CLOSURE_CODE(a1) == CODE(rt_continue) ? intern("continuation", 12, &vm) : FALSE;
    for (size_t i = 1; i < n; i++) VECTOR_REF(parts, i) = CLOSURE_VAR(a1, i - 1);
    RETURN(parts);
}

/*
** (%stack-frame k i): the frame at word i of the continuation object k, as
** #(info names next value ...), where next is the place of the next frame; or #f
** at the end. For an underflow frame, `names` is #t, and the values are the
** continuation and the place where the stack goes on. Frames of the runtime
** have #f as info, except where a primitive failed: that is the procedure.
*/
SEGMENT(rt_stack_frame)
{
    word *image = STACK_IMAGE(a1);
    size_t i = UNFIX(a2), end = IMAGE_WORDS(a1), next = i + 1;
    if (i >= end) RETURN(FALSE);
    word code = image[i];
    const struct code_info *c = find_code(code);
    if (c) for (word l = c->saved; IS_PAIR(l); l = CDR(l)) next++;
    else while (next < end && TAG_OF(image[next]) != TAG_CODE) next++;
    size_t n = next - i - 1 + 3;
    POLL_MORE(rt_stack_frame, 2, n + 1);
    word frame = TAG_PTR(hp, TAG_OBJECT);
    hp += n + 1;
    HEADER_OF(frame) = HEADER(KIND_VECTOR, n);
    VECTOR_REF(frame, 0) = c ? c->info : code == CODE(rt_after_trap) ? image[i + 1] : FALSE;
    VECTOR_REF(frame, 1) = c ? c->saved : code == CODE(rt_underflow) ? TRUE : NIL;
    VECTOR_REF(frame, 2) = FIX(next);
    for (size_t j = 3; j < n; j++) VECTOR_REF(frame, j) = image[i + j - 2];
    RETURN(frame);
}

CHECKED(rt_closure_parts, 1)
CHECKED(rt_stack_frame, 2)
