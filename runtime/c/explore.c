/*
** explore.c - calling the explorer of schedules
** =============================================
**
** Empty unless compiled with -DEXPLORE: see explore.h. There is one OS thread
** then, and no ticker. The processors that are explored are continuations, kept by
** lib/explore.scm. What makes them processors is saved here, in the frame of each
** step: which thread they run, and whether they are leaving it.
*/
#include "runtime.h"
#include "explore.h"

#ifdef EXPLORE

word explorer = FALSE, explored_clock = FIX(0);
struct step_here step_here;
int notice, poked, missed;

DECLARE(rt_stepped);
DECLARE(rt_step_again);

/*
** (%step operation object field old): announce a step, wait for our turn. The explorer
** returns -1 if an interruption shall be noticed here, or -2 if the time slice ends
** here, or a procedure to be called; after that the step is announced again.
**
**     [CODE(rt_stepped)] [thread] [leaving] [operation] [object] [field] [old]
*/
SEGMENT(rt_step)
{
    if (!EXPLORING) RETURN(VOID);
    POLL(rt_step, 4);
    word a4 = MORE(4);
    FRAME(6, rt_stepped);
    SAVED(1) = vm.thread, SAVED(2) = FIX(vm.leaving);
    SAVED(3) = a1, SAVED(4) = a2, SAVED(5) = a3, SAVED(6) = a4;
    MORE(4) = a4, MORE(5) = FIX(vm.leaving), MORE(6) = poked ? TRUE : FALSE;
    poked = 0;
    ARGC(6);
    JUMP3(CODE_OF(explorer), explorer, a1, a2, a3);
}

SEGMENT(rt_stepped)
{
    vm.thread = SAVED(1), vm.leaving = (int)UNFIX(SAVED(2));
    if (missed && vm.leaving) vm.leaving |= MISSED;
    missed = 0;
    if (IS_CLOSURE(a1)) {                                   /* the handler of a signal */
        sp[0] = CODE(rt_step_again);
        ARGC(0);
        JUMP0(CODE_OF(a1), a1);
    }
    if (a1 == FIX(-1) || a1 == FIX(-2)) {
        sp[0] = CODE(rt_step_again);
        if (a1 == FIX(-2)) JUMP0(rt_yield, UNUSED);
        notice = 1;
        FORWARD(rt_serve_signals);
    }
    POP_FRAME(6);
    RETURN(a1);
}

SEGMENT(rt_step_again)
{
    a1 = SAVED(3), a2 = SAVED(4), a3 = SAVED(5), MORE(4) = SAVED(6);
    POP_FRAME(6);
    JUMP3(rt_step, UNUSED, a1, a2, a3);
}

/* A step of a segment written in C: as rt_retry in control.c, then go on after STEP. None of these reads `self`. */
SEGMENT(rt_step_passed)
{
    step_here.passed = 1;
    POP_FRAME(0);
    RETURN(a1);
}

SEGMENT(rt_step_here)
{
    size_t n = vm.retry_count;                              /* at most 3 */
    word arguments[REGISTER_ARGS] = { a1, a2, a3 };
    FRAME(n + 3, rt_restart);
    SAVED(1) = vm.retry_segment, SAVED(2) = FIX(n), SAVED(3) = NOTHING;
    for (size_t i = 0; i < n; i++) SAVED(4 + i) = arguments[i];
    FRAME(0, rt_step_passed);
    MORE(4) = step_here.old;
    JUMP3(rt_step, UNUSED, step_here.operation, step_here.object, step_here.field);
}

/* (%explore f): from now on f is the explorer; #f: the program runs as usual. */
SEGMENT(rt_explore)
{
    static int known;
    if (!known) add_root(&explorer), known = 1;
    start_scheduler();
    explorer = a1;
    poked = missed = 0;
    step_here.passed = 0;
    RETURN(VOID);
}

/* (%set-clock! ns): what %clock returns to the program. */
SEGMENT(rt_set_clockX)
{
    explored_clock = a1;
    RETURN(VOID);
}

/* (%miss!): the context that goes on now has been poked while it held interruptions back. */
SEGMENT(rt_missX)
{
    missed = 1;
    RETURN(VOID);
}

CHECKED(rt_missX, 0)
CHECKED(rt_step, 4)
CHECKED(rt_explore, 1)
CHECKED(rt_set_clockX, 1)

#endif
