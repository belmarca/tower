/*
** poll.c - threads waiting for files, pipes, sockets, terminals
** =============================================================
**
** A green thread that reads from a pipe should not stop the processor it runs
** on. So before reading, lib/input.scm asks for the file descriptor to be
** ready:
**
**     (%wait-for-fd fd write? thread)
**
** adds the suspended thread to those waiting for fd, and returns #t; or returns
** #f if there is no need to wait: fd is ready, is a file on disk, or is not
** valid, in which case the operation itself will say so.
**
** An OS thread of its own, started when first needed, asks the operating system
** (epoll) which descriptors are ready, and makes their threads ready.
**
** Locks: idle_lock of scheduler.c protects everything here. The collector takes
** it too, as our OS thread is not a processor and does not stop for it.
*/
#define _GNU_SOURCE
#include "runtime.h"
#include <errno.h>
#include <poll.h>
#include <sys/epoll.h>
#include <unistd.h>

/* All threads waiting for one descriptor form a list, linked by index. */
static struct waiter { word thread; struct host_call *host; int next; short events; } *waiters;
static int waiter_count, waiter_size, free_waiters = -1;    /* free_waiters: list of unused ones */
static int *first;                                      /* first[fd]: its list, or -1 */
static int first_size;
static int waiting;                                     /* number of threads */
static int epoll = -1;

#ifdef REPLAY                                           /* the processor itself asks: poll_files */
# define EPOLL 0
#else
# define EPOLL 1
#endif

int threads_poll(void) { return waiting; }

static void *grow(void *p, int *size, int wanted, size_t each)
{
    while (*size < wanted) *size = 2 * *size + 64;
    p = realloc(p, *size * each);
    if (!p) fatal("out of memory");
    return p;
}

/* Tell the system what the threads in the list of fd wait for. False if it is a
** descriptor that never makes anybody wait. */
static int watch(int fd)
{
    struct epoll_event e = { .events = EPOLLONESHOT, .data.fd = fd };
    for (int i = first[fd]; i >= 0; i = waiters[i].next) e.events |= waiters[i].events;
    return epoll_ctl(epoll, EPOLL_CTL_MOD, fd, &e) == 0
        || (errno == ENOENT && epoll_ctl(epoll, EPOLL_CTL_ADD, fd, &e) == 0);
}

/* Take the waiter *link out of its list. */
static void remove_waiter(int *link)
{
    int i = *link;
    *link = waiters[i].next;
    waiters[i] = (struct waiter){ FALSE, NULL, free_waiters, 0 };
    free_waiters = i;
    __atomic_store_n(&waiting, waiting - 1, __ATOMIC_RELAXED);
}

/* Make ready the threads waiting for one of these events on fd. */
static void wake_waiters(int fd, unsigned events)
{
    if (events & (EPOLLERR | EPOLLHUP)) events |= EPOLLIN | EPOLLOUT;
    for (int *link = &first[fd]; *link >= 0; ) {
        struct waiter *w = &waiters[*link];
        if (w->events & events) {
            push_from_outside(w->thread, w->host);
            remove_waiter(link);
        } else
            link = &w->next;
    }
}

#ifdef REPLAY
/* The same without another OS thread, where replay.c asks for it. */
int poll_files(int wait, word until)
{
    static struct pollfd *p;
    static int size;
    int n = 0, ready;
    if (!waiting && !wait) return 0;
    if (replay_playing()) {
        if (wait ? (ready = (int)replay_get('I')) < 0 : !replay_optional('P', 0)) return -1;
        if (!wait) ready = (int)replay_more(0);
        for (int i = 0; i < ready; i++) {
            int fd = (int)replay_more(0);
            wake_waiters(fd, (unsigned)replay_more(0));
        }
        replay_end();
        return ready;
    }
    for (int fd = 0; fd < first_size; fd++) {
        if (first[fd] < 0) continue;
        if (n == size) p = grow(p, &size, n + 1, sizeof *p);
        p[n] = (struct pollfd){ .fd = fd };
        for (int i = first[fd]; i >= 0; i = waiters[i].next) p[n].events |= waiters[i].events;
        n++;
    }
    struct timespec t = { 0 };
    word now = clock_ns();
    if (until > now) t = (struct timespec){ (until - now) / 1000000000, (until - now) % 1000000000 };
    ready = ppoll(p, n, wait && !until ? NULL : &t, NULL);
    if (ready < 0 && errno != EINTR) fatal("poll failed");
    if (wait) replay_put('I', ready);
    else if (!replay_optional('P', ready > 0)) return 0;
    else replay_more(ready);
    if (ready < 0) return -1;
    for (int i = 0; i < n; i++)
        if (p[i].revents) {
            replay_more(p[i].fd);
            replay_more(p[i].revents);
            wake_waiters(p[i].fd, p[i].revents);
        }
    return ready;
}
#endif

static void *poller(void *unused)
{
    struct epoll_event e[64];
    for (;;) {
        int n = epoll_wait(epoll, e, 64, -1);
        if (n < 0 && errno != EINTR) fatal("epoll_wait failed");
        lock_scheduler();
        for (int i = 0; i < n; i++) {
            wake_waiters(e[i].data.fd, e[i].events);
            if (first[e[i].data.fd] >= 0) watch(e[i].data.fd);
        }
        unlock_scheduler();
        if (n > 0) wake_somebody();
    }
    return unused;
}

/* Close fd. Whoever waits for it will find out when trying: so we close it before
** waking them, or they could try too soon, and wait again. And nobody may begin to wait in
** between: hence the lock. */
int poll_close(int fd)
{
    if (EPOLL && __atomic_load_n(&epoll, __ATOMIC_ACQUIRE) < 0) return close(fd);
    lock_scheduler();
    int r = REPLAYED('x', close(fd));
    if (fd >= 0 && fd < first_size) wake_waiters(fd, EPOLLIN | EPOLLOUT);
    unlock_scheduler();
    wake_somebody();
    return r;
}

/* For the collector. */
void visit_waiters(void (*visit)(word *))
{
    for (int i = 0; i < waiter_count; i++) visit(&waiters[i].thread);
}

SEGMENT(rt_wait_for_fd)
{
    if (!IS_FIXNUM(a1)) TRAP(FALSE, intern("%wait-for-fd", 12, &vm), a1, a2);
    int fd = (int)UNFIX(a1);
    short events = a2 == FALSE ? POLLIN : POLLOUT;      /* the same numbers as EPOLLIN and EPOLLOUT */
    struct pollfd p = { .fd = fd, .events = events };
    if (REPLAYED('f', fd < 0 || poll(&p, 1, 0) != 0)) RETURN(FALSE);

    start_scheduler();
    lock_scheduler();
    if (epoll < 0 && EPOLL) {
        pthread_t t;
        __atomic_store_n(&epoll, epoll_create1(EPOLL_CLOEXEC), __ATOMIC_RELEASE);
        if (epoll < 0 || pthread_create(&t, NULL, poller, NULL)) fatal("cannot wait for files");
    }
    if (fd >= first_size) {
        int old = first_size;
        first = grow(first, &first_size, fd + 1, sizeof *first);
        for (int i = old; i < first_size; i++) first[i] = -1;
    }
    int i = free_waiters;
    if (i >= 0) free_waiters = waiters[i].next;
    else {
        if (waiter_count == waiter_size) waiters = grow(waiters, &waiter_size, waiter_count + 1, sizeof *waiters);
        i = waiter_count++;
    }
    waiters[i] = (struct waiter){ a3, waits_in(a3), first[fd], events };
    first[fd] = i;
    __atomic_store_n(&waiting, waiting + 1, __ATOMIC_RELAXED);
    int watched = EPOLL ? watch(fd) : 1;
    if (!watched) remove_waiter(&first[fd]);
    unlock_scheduler();
    RETURN(watched ? TRUE : FALSE);
}

/* (%cancel-wait-for-fd fd thread): if it is still waiting, nobody will wake it. Was it? */
SEGMENT(rt_cancel_wait_for_fd)
{
    int fd = (int)UNFIX(a1), found = 0;
    lock_scheduler();
    if (fd >= 0 && fd < first_size)
        for (int *link = &first[fd]; *link >= 0 && !found; link = &waiters[*link].next)
            if (waiters[*link].thread == a2) { remove_waiter(link); found = 1; break; }
    unlock_scheduler();
    RETURN(BOOL(found));
}

CHECKED(rt_wait_for_fd, 3)
CHECKED(rt_cancel_wait_for_fd, 2)
