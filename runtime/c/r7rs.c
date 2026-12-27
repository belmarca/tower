/*
** r7rs.c - what only the R7RS layer (lib/r7rs/) asks of the system
** ================================================================
*/
#define _GNU_SOURCE
#include <sys/resource.h>
#include <poll.h>
#include <time.h>
#include "runtime.h"

#define FAIL(name, a)  TRAP(FALSE, intern(name, sizeof name - 1, &vm), a, FALSE)

/* (%ready? fd): can we read without waiting? */
SEGMENT(rt_readyP)
{
    if (!IS_FIXNUM(a1)) FAIL("%ready?", a1);
    struct pollfd p = { .fd = (int)UNFIX(a1), .events = POLLIN };
    RETURN(BOOL(REPLAYED('?', poll(&p, 1, 0) > 0)));
}

/* (%wall-clock): microseconds since 1970 (nanoseconds do not fit a fixnum) */
SEGMENT(rt_wall_clock)
{
    struct timespec t;
    clock_gettime(CLOCK_REALTIME, &t);
    RETURN(FIX(REPLAYED('w', (word)t.tv_sec * 1000000 + t.tv_nsec / 1000)));
}

/* (%usage n): of the program so far, 0: bytes allocated; nanoseconds, 1: of all processors, 2: of them in the program itself, and 3: in the system,
** 4: in the collector, by the clock on the wall; page faults, 5: minor, and 6: major; 7: bytes of the heap in use now. 2 and 3 are rough, as the system counts them. */
SEGMENT(rt_usage)
{
    if (!IS_FIXNUM(a1)) FAIL("%usage", a1);
    int what = (int)UNFIX(a1);
    word n = 0;
    if (what == 0) n = (word)bytes_allocated(hp);
    else if (what == 4) n = collecting_ns();
    else if (what == 7) n = (word)heap_in_use();
    else if (what == 1) {
        struct timespec t;
        clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
        n = (word)t.tv_sec * 1000000000 + t.tv_nsec;
    } else {
        struct rusage u;
        getrusage(RUSAGE_SELF, &u);
        struct timeval t = what == 2 ? u.ru_utime : u.ru_stime;
        n = what == 5 ? (word)u.ru_minflt : what == 6 ? (word)u.ru_majflt : ((word)t.tv_sec * 1000000 + t.tv_usec) * 1000;
    }
    RETURN(FIX(REPLAYED('u', n)));
}

/* (%gc-count): how many garbage collections there have been, i.e. how often addresses changed */
SEGMENT(rt_gc_count)
{
    RETURN(FIX((word)collection_count()));
}

