/*
** explore.h - the points where the exploration of schedules may switch
** ====================================================================
**
** Compiled with -DEXPLORE, for programs that check all schedules of a few threads
** (docs/REPLAY.md, lib/explore.scm). Otherwise, everything here expands to nothing.
**
** The operations of scheduler.c are used by several processors at once. To
** explore what can happen then, all of them are played by one OS thread, which
** switches between them at *steps*: before each access to something that they
** share. A segment that begins with
**
**     STEP(name, n, operation, object, field, old);
**
** works like one that begins with POLL (vm.h): its n arguments are saved in a frame,
** and the explorer is called. When it is the turn of this processor again, the
** segment starts once more, and goes on after the STEP. A POLL must come before.
**
** A segment with several accesses is cut in as many pieces, by
**
**     NEXT_STEP(name, n, operation, object, field, old);
**
** which ends this segment, and starts another one with that name. Only the n first
** of a1 a2 a3 reach the other side.
*/
#ifndef EXPLORE_H
#define EXPLORE_H

/*
** One rule: when a segment starts again, its arguments are there, but what it expects
** on the stack may still be in the heap. So a segment that is returned to must pop its
** frame, and leave the steps to another one.
*/

/* The numbers are known to lib/explore.scm. */
enum step {
    STEP_READ, STEP_WRITE, STEP_CAS,                    /* of a field; for CAS, `old` is the value expected */
    STEP_SUSPEND,                                       /* write `resume`, where an interruption is noticed */
    STEP_END,                                           /* the processor has nothing to do any more */
    STEP_FAILED,                                        /* object: a message */
    STEP_POKE,
    STEP_SLEEP, STEP_CANCEL_SLEEP,                      /* field: until when */
    STEP_CLOCK,
    STEP_AWAIT,                                         /* go on when something we have seen changes */
    STEP_RUN, STEP_LOOK,                                /* say that a thread is running; look at `pending` */
    STEP_LET_GO                                         /* interruptions may come again, see HOLD in vm.h */
};

#ifdef EXPLORE

DECLARE(rt_step_here);
extern word explorer;                                   /* a procedure while a program is being explored, or #f */
extern word explored_clock;
extern struct step_here { word operation, object, field, old; int passed; } step_here;

# define EXPLORING  (explorer != FALSE)

/* Interruptions are noticed where the explorer says so, not whenever a space test fails. */
extern int notice;
# define MAY_NOTICE()  (!EXPLORING || (notice && !(notice = 0)))

/* What interrupt(&vm) does: from now on, the thread must notice. */
extern int poked, missed;                               /* missed: a poke came while we held it back */
# define INTERRUPT_SELF()  do { if (EXPLORING) poked = 1; else interrupt(&vm); } while (0)

# define STEP(name, n, op, x, i, expected)                                  \
    do {                                                                    \
        if (EXPLORING && !step_here.passed) {                               \
            step_here = (struct step_here){ FIX(op), x, FIX(i), expected, 0 }; \
            vm.retry_segment = (word)(uintptr_t)(name);                     \
            vm.retry_count = (n);                                           \
            FORWARD(rt_step_here);                                          \
        }                                                                   \
        step_here.passed = 0;                                               \
    } while (0)

# define NEXT_STEP(name, n, op, x, i, expected)                             \
        DECLARE(name);                                                      \
        FORWARD(name);                                                      \
    }                                                                       \
    SEGMENT(name)                                                           \
    {                                                                       \
        STEP(name, n, op, x, i, expected)

/* Instead of looking for a thread to run: each that is ready gets a processor of its own. */
# define LAST_STEP()                                                        \
    do {                                                                    \
        if (EXPLORING) {                                                    \
            step_here = (struct step_here){ FIX(STEP_END), FALSE, FALSE, FALSE, 0 }; \
            vm.retry_segment = (word)(uintptr_t)rt_schedule;                \
            vm.retry_count = 0;                                             \
            FORWARD(rt_step_here);                                          \
        }                                                                   \
    } while (0)

# define FAILED(message)                                                    \
    do {                                                                    \
        if (EXPLORING) {                                                    \
            step_here = (struct step_here){ FIX(STEP_FAILED), intern(message, sizeof message - 1, &vm), FALSE, FALSE, 0 }; \
            vm.retry_segment = (word)(uintptr_t)rt_schedule;                \
            vm.retry_count = 0;                                             \
            FORWARD(rt_step_here);                                          \
        }                                                                   \
        fatal(message);                                                     \
    } while (0)

#else

# define EXPLORING                            0
# define MAY_NOTICE()                         1
# define INTERRUPT_SELF()                     INTERRUPT(&vm)
# define STEP(name, n, op, x, i, old)         ((void)0)
# define NEXT_STEP(name, n, op, x, i, old)    ((void)0)
# define LAST_STEP()                          ((void)0)
# define FAILED(message)                      fatal(message)

#endif
#endif
