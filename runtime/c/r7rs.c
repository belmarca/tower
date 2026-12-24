/*
** r7rs.c - what only the R7RS layer (lib/r7rs/) asks of the system
** ================================================================
*/
#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include "runtime.h"

#define FAIL(name, a)  TRAP(FALSE, intern(name, sizeof name - 1, &vm), a, FALSE)

/* (%unlink path): 0, or negative on error */
SEGMENT(rt_unlink)
{
    if (!IS_STRING(a1)) FAIL("%unlink", a1);
    char path[4096];
    size_t n = STRING_LENGTH(a1);
    if (n >= sizeof path) RETURN(FIX(-ENAMETOOLONG));
    memcpy(path, STRING_BYTES(a1), n);
    path[n] = 0;
    RETURN(FIX(REPLAYED('u', unlink(path) < 0 ? -errno : 0)));
}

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

/* (%gc-count): how many garbage collections there have been, i.e. how often addresses changed */
SEGMENT(rt_gc_count)
{
    RETURN(FIX((word)collection_count()));
}

CHECKED(rt_unlink, 1)
CHECKED(rt_readyP, 1)
CHECKED(rt_wall_clock, 0)
CHECKED(rt_gc_count, 0)
