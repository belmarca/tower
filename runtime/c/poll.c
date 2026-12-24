/*
** poll.c - threads waiting for files, pipes, sockets, terminals
** =============================================================
**
** A green thread that reads from a pipe should not stop the processor it runs
** on. So before reading, lib/input.scm asks for the file descriptor to be
** ready:
**
**     (%wait-for-fd fd write? thread until)
**
** adds the suspended thread to those waiting for fd, and returns #t; or returns
** #f if there is no need to wait: fd is ready, is a file on disk, or is not
** valid, in which case the operation itself will say so. If `until` is not #f, the
** thread is a sleeper too, and wakes up at that time at the latest. If fd is ready
** first, it is still among the sleepers when it goes on, and must do %cancel-sleep.
**
** Which descriptors are ready is a question to the operating system (epoll),
** asked by the scheduler: see poll_files.
**
** Locks: idle_lock of scheduler.c protects everything here. The collector takes
** it too, as those who ask do not stop for it.
*/
#include "runtime.h"
#include <errno.h>
#include <poll.h>
#include <sys/epoll.h>
#include <sys/eventfd.h>
#include <unistd.h>

/* All threads waiting for one descriptor form a list, linked by index. */
static struct waiter { word thread; struct host_call *host; int next; short events; } *waiters;
static int waiter_count, waiter_size, free_waiters = -1;    /* free_waiters: list of unused ones */
static int *first;                                      /* first[fd]: its list, or -1 */
static int first_size;
static int waiting;                                     /* number of threads */
static int epoll = -1, alarm_fd;                        /* alarm_fd: ready if poll_files shall return */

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

/* Remove the first of the list that starts at link. */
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

int stop_waiting(int fd, word thread)
{
    for (int *link = &first[fd]; *link >= 0; link = &waiters[*link].next)
        if (waiters[*link].thread == thread) return remove_waiter(link), 1;
    return 0;
}

/* Called once, by start_scheduler. */
void start_polling(void)
{
    epoll = epoll_create1(EPOLL_CLOEXEC);
    alarm_fd = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK);
    struct epoll_event e = { .events = EPOLLIN, .data.fd = alarm_fd };
    if (epoll < 0 || alarm_fd < 0 || epoll_ctl(epoll, EPOLL_CTL_ADD, alarm_fd, &e)) fatal("cannot wait for files");
}

/* Make ready the threads whose descriptors are. If there are none, wait for so long, or
** for ever if `time` is NULL, or until poll_alarm. */
static int poll_for(const struct timespec *time)
{
    struct epoll_event e[64];
    int n = epoll_pwait2(epoll, e, 64, time, NULL), found = 0;
    if (n < 0 && errno != EINTR) fatal("epoll_pwait2 failed");
    if (n <= 0) return 0;
    lock_scheduler();
    for (int i = 0; i < n; i++) {
        int fd = e[i].data.fd;
        if (fd == alarm_fd) continue;
        wake_waiters(fd, e[i].events);
        if (first[fd] >= 0) watch(fd);
        found++;
    }
    unlock_scheduler();
    return found;
}

/* Called without the lock; and as this takes time, the collector must not wait for us. */
int poll_files(word until)
{
    word now = until == ~(word)0 ? 0 : clock_ns(), left = until > now ? until - now : 0;
    return poll_for(now ? &(struct timespec){ left / 1000000000, left % 1000000000 } : NULL);
}

int poll_now(void)
{
    return __atomic_load_n(&waiting, __ATOMIC_RELAXED) ? poll_for(&(struct timespec){ 0, 0 }) : 0;
}

/* Only the scheduler's watchman waits, so only it turns the alarm off, holding the lock. */
void poll_alarm(int on)
{
    uint64_t n = 1;
    ssize_t r = on ? write(alarm_fd, &n, sizeof n) : read(alarm_fd, &n, sizeof n);
    (void)r;
}

/* fd has just been closed: whoever waits for it will find out when trying. Not
** before: they could try too soon, and wait again. The number may already belong
** to another file, for which others wait; then these try once in vain. */
void poll_closed(int fd)
{
    if (!__atomic_load_n(&waiting, __ATOMIC_RELAXED)) return;
    lock_scheduler();
    if (fd >= 0 && fd < first_size) wake_waiters(fd, EPOLLIN | EPOLLOUT);
    unlock_scheduler();
    wake_somebody();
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
    word until = MORE(4);
    short events = a2 == FALSE ? POLLIN : POLLOUT;      /* the same numbers as EPOLLIN and EPOLLOUT */
    struct pollfd p = { .fd = fd, .events = events };
    if (fd < 0 || poll(&p, 1, 0) != 0) RETURN(FALSE);

    start_scheduler();
    lock_scheduler();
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
    int watched = watch(fd);
    if (!watched) remove_waiter(&first[fd]);
    else if (until != FALSE) sleep_until(UNFIX(until), a3, fd);
    unlock_scheduler();
    RETURN(watched ? TRUE : FALSE);
}

CHECKED(rt_wait_for_fd, 4)
