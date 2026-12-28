/*
** scheduler.c - green threads on several cores
** ============================================
**
** A green thread is a record of the language (lib/threads.scm), whose first
** field, `resume`, says how to go on: a continuation, or for a new thread a
** closure to call. Everything else about threads (join, mutexes, channels...)
** is written in the language, with these operations:
**
**     (%suspend f)   save the stack in the current thread, then call (f thread).
**                    If f returns, the thread just goes on. Otherwise f has put
**                    the thread where somebody will find it, and calls:
**     (%schedule)    abandon the stack and run some other thread
**     (%ready! t)    let t run again
**     (%yield)       let others run
**     (%sleep ns)    let others run for some time
**
** Saving the stack makes it an object of the heap. From then on any processor
** can run the thread, even before the one that saved it has called %schedule.
**
** There is a processor (an OS thread) for each core, started when the first
** green thread is. Each has a queue of threads ready to run; when it is empty,
** the processor steals from the others, and when nothing is found, sleeps.
** (Work stealing: Blumofe, Leiserson, FOCS 1994.)
*/
#define _GNU_SOURCE
#include <time.h>
#include <unistd.h>
#include "runtime.h"
#include "explore.h"

/* The fields of threads: see lib/threads.scm. */
#define THREAD_RESUME(t)     RECORD_REF(t, thread_resume)
#define THREAD_SLOT(t)       RECORD_REF(t, thread_slot)
#define THREAD_PENDING(t)    RECORD_REF(t, thread_pending)
#define THREAD_WAITS_FOR(t)  RECORD_REF(t, thread_waits_for)

/*
** What THREAD_RESUME can be:
**
**     #f              the thread is running, or has ended
**     a closure       it is new: call this
**     a continuation  return to it
**     a vector        [continuation, host call]: it waits inside a callback, on the
**                     C stack of that call
*/


/* ---- Queues ------------------------------------------------------------------------ */

/*
** The threads ready to run on a processor: slots head..tail-1, modulo the size.
** Only the owner adds, at the tail. Everybody takes from the head, by moving it
** with compare-and-swap. A slot is not reused before the head has passed it, so
** if the swap succeeds, what was read before from the slot was good.
*/
#define QUEUE_SIZE 256

struct queue {
    _Alignas(64) size_t head;
    _Alignas(64) size_t tail;
    word slot[QUEUE_SIZE];
};

static struct queue *queues;                            /* one for each processor */

/* Threads that did not fit in the queue of their processor; the first is the oldest. */
static word  *overflow;
static size_t overflow_first, overflow_count, overflow_size;
#define OVERFLOW(i)  overflow[(overflow_first + (i)) % overflow_size]
static pthread_mutex_t overflow_lock = PTHREAD_MUTEX_INITIALIZER;

/*
** Only one processor can continue a thread suspended inside a callback (see
** hostcall.h). Such a thread resumes with a vector #(continuation host-call), and
** instead of a queue goes to the list `ready` of that processor.
*/
static struct host_call *waits_in(word thread)
{
    word resume = THREAD_RESUME(thread);
    return IS_VECTOR(resume) ? (struct host_call *)AT_ADDRESS(VECTOR_REF(resume, 1)) : NULL;
}

static void push_ready(struct host_call *h)
{
    struct host_call **ready = &h->processor->ready;        /* h may be gone as soon as it is in the list */
    h->next_ready = __atomic_load_n(ready, __ATOMIC_RELAXED);
    while (!__atomic_compare_exchange_n(ready, &h->next_ready, h, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) ;
}

static void push_overflow(word thread)
{
    pthread_mutex_lock(&overflow_lock);
    if (overflow_count == overflow_size) {
        size_t size = 2 * overflow_size + 1024;
        word *larger = malloc(size * sizeof(word));
        if (!larger) fatal("out of memory");
        for (size_t i = 0; i < overflow_count; i++) larger[i] = OVERFLOW(i);
        free(overflow);
        overflow = larger, overflow_first = 0, overflow_size = size;
    }
    OVERFLOW(overflow_count) = thread;
    __atomic_store_n(&overflow_count, overflow_count + 1, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&overflow_lock);
}

/* Returns true if another processor must be told, with wake_all. */
static int push(struct processor *P, word thread)
{
    if (EXPLORING) return push_overflow(thread), 0;     /* for rt_made_ready */
    struct host_call *h = waits_in(thread);
    if (h) {
        struct processor *owner = h->processor;
        push_ready(h);
        return owner != P;
    }
    struct queue *q = &queues[P->id];
    size_t head = __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);
    if (q->tail - head < QUEUE_SIZE) {
        __atomic_store_n(&q->slot[q->tail % QUEUE_SIZE], thread, __ATOMIC_RELAXED);
        __atomic_store_n(&q->tail, q->tail + 1, __ATOMIC_RELEASE);
    } else
        push_overflow(thread);
    return 0;
}

/* Take a thread from q; 0 if there is none. */
static word take(struct queue *q)
{
    size_t head = __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);
    for (;;) {
        if (head == __atomic_load_n(&q->tail, __ATOMIC_ACQUIRE)) return 0;
        word thread = __atomic_load_n(&q->slot[head % QUEUE_SIZE], __ATOMIC_RELAXED);
        if (__atomic_compare_exchange_n(&q->head, &head, head + 1, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE))
            return thread;
    }
}

/* Take one of the overflow, and move up to `more` others to our queue, where there must be room. */
static word take_overflow(struct processor *P, int more)
{
    word thread = 0;
    if (__atomic_load_n(&overflow_count, __ATOMIC_ACQUIRE) == 0) return 0;
    pthread_mutex_lock(&overflow_lock);
    for (int i = 0; i <= more && overflow_count; i++) {
        word t = OVERFLOW(0);
        overflow_first = (overflow_first + 1) % overflow_size;
        __atomic_store_n(&overflow_count, overflow_count - 1, __ATOMIC_RELEASE);
        if (thread) {
            struct queue *q = &queues[P->id];
            __atomic_store_n(&q->slot[q->tail % QUEUE_SIZE], t, __ATOMIC_RELAXED);
            __atomic_store_n(&q->tail, q->tail + 1, __ATOMIC_RELEASE);
        } else
            thread = t;
    }
    pthread_mutex_unlock(&overflow_lock);
    return thread;
}

/* Is there something in q? */
static int occupied(struct queue *q)
{
    return __atomic_load_n(&q->head, __ATOMIC_ACQUIRE) != __atomic_load_n(&q->tail, __ATOMIC_ACQUIRE);
}

/* Take half of what another processor has. */
static word steal_from(struct processor *P, struct queue *victim)
{
    word thread = take(victim);
    size_t more = (__atomic_load_n(&victim->tail, __ATOMIC_RELAXED) - __atomic_load_n(&victim->head, __ATOMIC_RELAXED)) / 2;
    for (size_t i = 0; thread && i < more && i < QUEUE_SIZE / 2; i++) {
        word t = take(victim);
        if (!t) break;
        push(P, t);
    }
    return thread;
}


/* ---- Sleeping threads ------------------------------------------------------------------ */

/* A binary heap: the first to wake up is at 0. Protected by idle_lock, except
** next_wake: the time of the first, or a time that never comes. Each thread knows
** its place, in its slot, so that a timer that is no longer needed can be removed.
** Some also wait for a file, fd; for the others it is -1. */
static struct sleeper { word when, thread; int fd; } *sleepers;
static size_t sleeper_count, sleeper_size;
#define NEVER  (~(word)0)
static word next_wake = NEVER;

static void set_next_wake(void)
{
    __atomic_store_n(&next_wake, sleeper_count ? sleepers[0].when : NEVER, __ATOMIC_RELAXED);
}
static int somebody_wakes(word time) { return __atomic_load_n(&next_wake, __ATOMIC_RELAXED) <= time; }

static void place(size_t i, struct sleeper s)
{
    sleepers[i] = s;
    STORE(THREAD_SLOT(s.thread), FIX(i));
}

/* Put s at i, where there is a hole, or closer to the first. */
static void move_up(size_t i, struct sleeper s)
{
    for (; i > 0 && sleepers[(i - 1) / 2].when > s.when; i = (i - 1) / 2) place(i, sleepers[(i - 1) / 2]);
    place(i, s);
}

static void add_sleeper(word when, word thread, int fd)
{
    if (sleeper_count == sleeper_size) {
        sleepers = realloc(sleepers, (sleeper_size = 2 * sleeper_size + 64) * sizeof *sleepers);
        if (!sleepers) fatal("out of memory");
    }
    move_up(sleeper_count++, (struct sleeper){ when, thread, fd });
    set_next_wake();
}

static word remove_sleeper(size_t i)
{
    word thread = sleepers[i].thread;
    size_t n = --sleeper_count;
    struct sleeper last = sleepers[n];
    if (i < n) {
        for (size_t child; (child = 2 * i + 1) < n; i = child) {
            if (child + 1 < n && sleepers[child + 1].when < sleepers[child].when) child++;
            if (last.when <= sleepers[child].when) break;
            place(i, sleepers[child]);
        }
        move_up(i, last);
    }
    STORE(THREAD_SLOT(thread), FALSE);
    set_next_wake();
    return thread;
}

/* If it waits for a file as well, it no longer does: it must not be made ready twice. */
int cancel_sleep(word thread)
{
    word i = THREAD_SLOT(thread);
    if (!IS_FIXNUM(i) || (size_t)UNFIX(i) >= sleeper_count || sleepers[UNFIX(i)].thread != thread) return 0;
    int fd = sleepers[UNFIX(i)].fd;
    remove_sleeper(UNFIX(i));
    if (fd >= 0) stop_waiting(fd, thread);
    return 1;
}


/* ---- Finding something to do --------------------------------------------------------------- */

/*
** A processor with an empty queue first searches: it looks at the queues of the
** others for some microseconds. If it finds nothing it sleeps, that is, becomes
** idle. Waking up an idle processor takes a system call, so we only do it if
** nobody is searching.
**
** One of the idle processors is the watchman: it sleeps in poll_files, waiting for
** files and for the first sleeper, and the others wait for `work`. When the watchman
** has something to do, nobody takes its place at once: often it will be back in a
** moment. The ticker sees to it that it does not take long.
*/
static pthread_mutex_t idle_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  work = PTHREAD_COND_INITIALIZER; /* signaled when there is some */
static int idle, searching;                             /* numbers of processors */
static pthread_cond_t busy;                             /* the ticker rests until some processor is */
static int resting;
static int watching, alarmed;                           /* is there a watchman? told to wake up? */
static word watch_until;                                /* when it will wake up by itself */

void lock_scheduler(void)           { pthread_mutex_lock(&idle_lock); }
void unlock_scheduler(void)         { pthread_mutex_unlock(&idle_lock); }

/* We hold idle_lock. */
static void wake_watchman(void)
{
    if (watching && !alarmed) alarmed = 1, poll_alarm(1);
}

/* Call after adding a thread to a queue. */
void wake_somebody(void)
{
    /* Either we see that a processor is idle or searching, or it sees the thread
    ** we added when it looks at the queues one last time: hence this fence, and
    ** its counterparts in search() and next_thread(). */
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    if (__atomic_load_n(&searching, __ATOMIC_RELAXED) || !__atomic_load_n(&idle, __ATOMIC_RELAXED)) return;
    pthread_mutex_lock(&idle_lock);
    if (idle > watching) pthread_cond_signal(&work);
    else wake_watchman();
    pthread_mutex_unlock(&idle_lock);
}

/* We hold idle_lock. */
void make_ready(word thread)
{
    if (push(&vm, thread)) {                                /* only one processor will do, but which? */
        pthread_cond_broadcast(&work);
        wake_watchman();
    }
}

void sleep_until(word when, word thread, int fd)
{
    add_sleeper(when, thread, fd);
    if (when < watch_until) wake_watchman();
}

/* The exact time can take microseconds to read. This is somewhat later, by less than 20 ms. */
static word about_now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC_COARSE, &t);
    return (word)t.tv_sec * 1000000000 + t.tv_nsec + 20000000;
}

/* The first sleeper goes to our queue. If it waits for a file as well, `%wait` shall not return the number of that file: that would
** say that the file is ready. Perhaps it is, and nobody had time to look: if all processors are busy, or the program was stopped for a
** while, the time is over for many whose input came long ago. So we ask, or a server under load would drop its clients. */
static void wake_first(void)
{
    int fd = sleepers[0].fd;
    word thread = remove_sleeper(0);
    if (fd >= 0) {
        int ready = file_ready(fd, thread);
        stop_waiting(fd, thread);
        if (!ready) STORE(THREAD_WAITS_FOR(thread), FALSE);
    }
    make_ready(thread);
}

/* All whose time has come. */
static void wake_sleepers(void)
{
    int woken = 0;
    if (__atomic_load_n(&next_wake, __ATOMIC_RELAXED) == NEVER) return;
#ifdef REPLAY                                           /* the log says how many */
    word t = clock_ns();
    if (!replay_optional('Z', somebody_wakes(t))) return;
    if (replay_playing()) for (woken = (int)replay_more(0); woken > 0; woken--) wake_first();
    else {
        for (; sleeper_count && sleepers[0].when <= t; woken++) wake_first();
        replay_more(woken);
    }
    replay_end();
#else
    if (!somebody_wakes(about_now())) return;
    word t = clock_ns();
    if (!somebody_wakes(t)) return;
    pthread_mutex_lock(&idle_lock);
    for (; sleeper_count && sleepers[0].when <= t; woken++) wake_first();
    pthread_mutex_unlock(&idle_lock);
    if (woken > 1) wake_somebody();
#endif
}

/* A thread that waited inside a callback on P and can go on, or 0. */
static word take_ready(struct processor *P)
{
    if (!P->ready_first && __atomic_load_n(&P->ready, __ATOMIC_RELAXED))
        for (struct host_call *h = __atomic_exchange_n(&P->ready, NULL, __ATOMIC_ACQ_REL), *next; h; h = next) {
            next = h->next_ready;                           /* reverse them */
            h->next_ready = P->ready_first;
            P->ready_first = h;
        }
    struct host_call *h = P->ready_first;
    if (!h) return 0;
    P->ready_first = h->next_ready;
    return h->thread;
}

/*
** What P can run without asking others. Our queue may never be empty, so now and
** then something else goes first. Most turns are short, and then the overflow,
** which has a lock, can wait for 64 of them. But if threads compute, each turn is
** a whole time slice, and those that poll.c woke up are in the overflow: we look
** there sooner, and take as many as we have room for.
*/
static word own_thread(struct processor *P)
{
    wake_sleepers();
    unsigned turn = P->turn++;
    word thread = 0;
    if (turn % 2) thread = take_ready(P);
    else if (turn % (P->interrupted ? 4 : 64) == 0) {
        struct queue *q = &queues[P->id];
        size_t used = q->tail - __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);        /* others only take from it */
        thread = take_overflow(P, (QUEUE_SIZE - used) / 2);
    }
    P->interrupted = 0;
#ifdef REPLAY
    if (turn % 64 == 0) ask_files(0, 0);
#endif
    if (!thread) thread = take(&queues[P->id]);
    if (!thread) thread = take_overflow(P, QUEUE_SIZE / 2);
    return thread ? thread : take_ready(P);
}

/*
** Look for something to steal, but only take what has been waiting since the
** last time we looked. Threads that communicate wake each other up all the time;
** the one that is ready will run in a moment, where its data is. Moving it to
** another processor would only slow it down. (Searching longer than this takes CPU
** time from others: with 20 rounds, a quarter of all in a web server on 16 cores.)
*/
#define ROUNDS  2
#define PAUSES  128                                     /* between rounds; 2 to 5 microseconds */

static word search(struct processor *P)
{
    size_t seen[MAX_PROCESSORS];
    word thread = 0;
    __atomic_add_fetch(&searching, 1, __ATOMIC_SEQ_CST);
    for (int round = 0; round < ROUNDS && !thread; round++) {
        int n = __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE);
        for (int i = 1; i < n && !thread; i++) {
            int v = (P->id + i) % n;
            size_t head = __atomic_load_n(&queues[v].head, __ATOMIC_ACQUIRE);
            if (round && seen[v] == head && occupied(&queues[v])) thread = steal_from(P, &queues[v]);
            seen[v] = head;
        }
        if (!thread) {
            for (int i = 0; i < PAUSES; i++) PAUSE();
            let_collect(P);
            thread = own_thread(P);
        }
    }
    int others = __atomic_sub_fetch(&searching, 1, __ATOMIC_SEQ_CST);
    if (thread && !others) wake_somebody();             /* there may be more where this came from */
    return thread;
}

/* Is there a thread that will go on inside a callback, once its processor has woken up? */
static int somebody_ready(void)
{
    for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE); i++)
        if (__atomic_load_n(&processors[i]->ready, __ATOMIC_ACQUIRE)) return 1;
    return 0;
}

/* We hold idle_lock. */
static int something_to_watch(void) { return sleeper_count || threads_poll(); }

/* We hold idle_lock, but not while we wait. Returns how many files are ready, for poll_wake. */
static int be_watchman(void)
{
    watch_until = next_wake;
    __atomic_store_n(&watching, 1, __ATOMIC_RELAXED);
    pthread_mutex_unlock(&idle_lock);
    int ready = poll_files(watch_until);
    pthread_mutex_lock(&idle_lock);
    __atomic_store_n(&watching, 0, __ATOMIC_RELAXED);
    if (alarmed) alarmed = 0, poll_alarm(0);
    return ready;
}

/* Why did next_thread return 0? Another processor may serve the signals before we do, so we cannot find out later. */
static _Thread_local int is_deadlock;

/* The next thread to run on P, or 0 if there are signals, or if all are waiting for each other. Our stack must be
** empty: we may have to wait, and there may be collections meanwhile. */
static word next_thread(struct processor *P)
{
    is_deadlock = 0;
#ifdef REPLAY                                           /* there are no others */
    for (;;) {
        word thread = own_thread(P);
        if (thread) return thread;
        if (signals_pending()) return 0;
        if (!sleeper_count && !threads_poll()) { is_deadlock = 1; return 0; }
        if (!replay_wait(sleeper_count ? sleepers[0].when : 0)) return 0;
    }
#endif
    for (;;) {
        /* If all are busy, somebody has to ask for files, too. */
        if (P->interrupted && !__atomic_load_n(&watching, __ATOMIC_RELAXED)) poll_now();
        word thread = own_thread(P);
        if (!thread && !__atomic_load_n(&watching, __ATOMIC_RELAXED)) {
            poll_now();
            thread = own_thread(P);
        }
        if (!thread && __atomic_load_n(&processor_count, __ATOMIC_RELAXED) > 1 && __atomic_load_n(&searching, __ATOMIC_RELAXED) < 2)
            thread = search(P);
        if (thread) return thread;
        if (signals_pending()) return 0;                /* whoever they are for may be waiting */

        begin_blocking(P);
        pthread_mutex_lock(&idle_lock);
        __atomic_store_n(&idle, idle + 1, __ATOMIC_RELAXED);
        __atomic_thread_fence(__ATOMIC_SEQ_CST);
        int deadlock = 0, ready = 0, found = __atomic_load_n(&overflow_count, __ATOMIC_ACQUIRE) > 0
                                             || __atomic_load_n(&vm.ready, __ATOMIC_ACQUIRE);
        for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE) && !found; i++)
            found = occupied(&queues[i]);
        if (!found) {
            if (!watching && something_to_watch())
                ready = be_watchman();
            else if (idle == __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE) && !something_to_watch() && !somebody_ready())
                deadlock = 1;
            else
                pthread_cond_wait(&work, &idle_lock);
        }
        __atomic_store_n(&idle, idle - 1, __ATOMIC_RELAXED);
        if (resting) resting = 0, pthread_cond_signal(&busy);
        pthread_mutex_unlock(&idle_lock);
        end_blocking(P);
        if (deadlock) { is_deadlock = 1; return 0; }
        if (ready) poll_wake(ready);
    }
}


/* ---- Processors ------------------------------------------------------------------------------- */

#define TIME_SLICE  5000000                             /* nanoseconds */
#define REST        100000000                           /* the same, if there is nothing to do */

/* If all processors wait, there is nothing to interrupt until one of them goes on. But signals
** can come, so have a look now and then. We hold idle_lock. */
static void rest(void)
{
    struct timespec until;
    clock_gettime(CLOCK_MONOTONIC, &until);
    until.tv_nsec += REST;
    if (until.tv_nsec >= 1000000000) until.tv_nsec -= 1000000000, until.tv_sec++;
    resting = 1;
    pthread_cond_timedwait(&busy, &idle_lock, &until);
    resting = 0;
}

/* An OS thread of its own: from time to time, interrupt all processors. They will notice at their next
** test for space. Those that have something else to do run another thread then. The others only go
** on, but have to read all variables and objects from memory again: GCC may keep what a loop reads in a register, so
** without this, a thread that waits for another one to change a variable might never see it. */
[[maybe_unused]] static void *ticker(void *unused)
{
    struct timespec slice = { 0, TIME_SLICE };
    for (;;) {
        nanosleep(&slice, NULL);
        pthread_mutex_lock(&idle_lock);
        if (idle == __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE)) rest();
        pthread_mutex_unlock(&idle_lock);
        int due = somebody_wakes(clock_ns());
        if (signals_pending()) wake_somebody();         /* if all wait, nobody else would see them */
        pthread_mutex_lock(&idle_lock);
        int unwatched = !watching && something_to_watch();
        if (unwatched) pthread_cond_signal(&work);      /* the next watchman, if somebody is idle */
        pthread_mutex_unlock(&idle_lock);
        for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE); i++) {
            struct queue *q = &queues[i];
            if (due || unwatched || __atomic_load_n(&overflow_count, __ATOMIC_RELAXED)
                || __atomic_load_n(&processors[i]->ready, __ATOMIC_RELAXED)
                || __atomic_load_n(&q->head, __ATOMIC_RELAXED) != __atomic_load_n(&q->tail, __ATOMIC_RELAXED))
                __atomic_store_n(&processors[i]->preempt, 1, __ATOMIC_RELAXED);
            interrupt(processors[i]);
        }
    }
    return unused;
}

static void *run_processor(void *unused)
{
    struct processor *P = &vm;
    P->dynamic = NIL;
    P->thread = FALSE;
    start_processor(P);
    host_start_processor();
    rt_schedule(P->sp, P->hp, FALSE, FALSE, FALSE, FALSE);
    return unused;
}

static void visit_threads(void (*visit)(word *))
{
    /* The processors are stopped, or idle: then they do not touch any thread. */
    visit_waiters(visit);
    for (int i = 0; i < processor_count; i++)
        for (size_t j = queues[i].head; j != queues[i].tail; j++) visit(&queues[i].slot[j % QUEUE_SIZE]);
    for (size_t i = 0; i < overflow_count; i++) visit(&OVERFLOW(i));
    for (size_t i = 0; i < sleeper_count; i++) visit(&sleepers[i].thread);
}

#ifdef REPLAY
int others_ready(void) { return queues && (occupied(&queues[0]) || overflow_count || sleeper_count || vm.ready || vm.ready_first); }
#endif

/* How many processors? One for each core, unless TOWER_CORES says otherwise. */
static int cores(void)
{
#if defined(EXPLORE) || defined(REPLAY)
    return 1;
#endif
    char *s = getenv("TOWER_CORES");
    long n = s && *s ? strtol(s, NULL, 10) : sysconf(_SC_NPROCESSORS_ONLN);
    return n < 1 ? 1 : n > MAX_PROCESSORS ? MAX_PROCESSORS : (int)n;
}

/* Called once, by the first processor, when it starts the first thread. */
void start_scheduler(void)
{
    if (queues) return;
    int n = cores();
    pthread_t t;
    queues = aligned_alloc(64, n * sizeof *queues);
    if (!queues) fatal("out of memory");
    memset(queues, 0, n * sizeof *queues);
    visit_scheduler_roots = visit_threads;
#ifdef REPLAY                                           /* replay.c counts the time */
    return;
#endif
    start_polling();
    pthread_condattr_t monotonic;
    pthread_condattr_init(&monotonic);
    pthread_condattr_setclock(&monotonic, CLOCK_MONOTONIC);
    pthread_cond_init(&busy, &monotonic);
#ifndef EXPLORE                                          /* there, threads run until they wait */
    if (pthread_create(&t, NULL, ticker, NULL)) fatal("cannot start an OS thread");
#endif
    for (int i = 1; i < n; i++)
        if (pthread_create(&t, NULL, run_processor, NULL)) fatal("cannot start an OS thread");
}


/* The end of a section in which a space test has failed in vain: let the next one fail again. */
void let_in(void)
{
    vm.leaving = 0;
    INTERRUPT_SELF();
}


/* ---- The operations --------------------------------------------------------------------------------- */

/*
** Drop the stack, run another thread.
**
** If we are in a callback, the others run on another C stack, and host_wait
** returns when our thread can go on. If the next thread is one that waited inside
** a callback, it is up to host_wait, on the C stack of that callback, to return it:
** we stay here until this C stack is needed again.
*/
static word thread_to_run(void)
{
    if (vm.host) return host_wait();
    for (;;) {
        word thread = next_thread(&vm);
        struct host_call *h = thread ? waits_in(thread) : NULL;
        if (!h) return thread;
        host_continue(h);
    }
}

SEGMENT(rt_schedule)
{
    start_scheduler();                                  /* the only thread may be the first to wait */
    sp = vm.high;
    __atomic_store_n(&vm.thread, FALSE, __ATOMIC_RELAXED);      /* rt_poke looks at it */
    if (EXPLORING && (vm.leaving & ~MISSED) != ON_THE_WAY && vm.leaving > (HELD | MISSED))      /* HELD: see %finish-thread */
        FAILED("a thread stops while it holds interruptions back");
    if (vm.leaving & MISSED && !EXPLORING) INTERRUPT(&vm);      /* it may be a signal */
    vm.leaving = 0;
    vm.dynamic = NIL;
    LAST_STEP();
    SAVE_REGISTERS();
    a1 = thread_to_run();
    LOAD_REGISTERS();
    sp = vm.high;
    if (!a1) {
        FRAME(0, rt_schedule_again);
        if (!is_deadlock) FORWARD(rt_serve_signals);
        TRAP(FALSE, intern("deadlock", 8, &vm), FALSE, FALSE);
    }
    /* Thread a1 is ours: its stack, and what it was waiting for or 'again (see %wait in lib/threads.scm). */
    NEXT_STEP(rt_run, 1, STEP_WRITE, a1, 1, FALSE);
    a2 = THREAD_RESUME(a1);
    if (a2 == FALSE) FAILED("a thread was made ready while it was running");
    THREAD_RESUME(a1) = FALSE;                          /* do not keep an old stack alive */
    NEXT_STEP(rt_run_why, 2, STEP_WRITE, a1, 8, FALSE);
    a3 = THREAD_WAITS_FOR(a1);
    STORE(THREAD_WAITS_FOR(a1), FALSE);
    /* First we say who is running, then look whether it is to be interrupted. Those who interrupt
    ** threads do it the other way round (rt_poke), so one of us will see the other. */
    NEXT_STEP(rt_run_thread, 3, STEP_RUN, a1, 0, FALSE);
    __atomic_exchange_n(&vm.thread, a1, __ATOMIC_SEQ_CST);
    NEXT_STEP(rt_run_look, 3, STEP_LOOK, a1, 7, FALSE);
    if (IS_CLOSURE(__atomic_load_n(&THREAD_PENDING(a1), __ATOMIC_SEQ_CST))) INTERRUPT_SELF();
    if (IS_VECTOR(a2)) a2 = VECTOR_REF(a2, 0);
    if (IS_CLOSURE(a2)) {
        FRAME(0, rt_schedule_again);
        JUMP0(ENTRY_OF(a2, 0), a2);
    }
    vm.sp = sp;
    push_underflow(&vm, a2, 0);
    sp = vm.sp;
    vm.dynamic = OBJECT_FIELD(a2, 1);
    RETURN(a3 == FALSE ? VOID : a3);
}

/* What a new thread returns to. */
SEGMENT(rt_schedule_again) { FORWARD(rt_schedule); }

/* (%poke thread): if it is running, it shall look at its pending field, soon. */
SEGMENT(rt_poke)
{
    STEP(rt_poke, 1, STEP_POKE, a1, 0, FALSE);
    for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE); i++)
        if (__atomic_load_n(&processors[i]->thread, __ATOMIC_SEQ_CST) == a1) INTERRUPT(processors[i]);
    RETURN(VOID);
}

/*
** (%suspend f)
**
** As soon as f has shown the thread to others, one of them may run it, while we
** are still on our way to %schedule. If our time slice ended just then, we would
** put the thread in our queue, and it would run twice. So as long as we are
** `leaving`, we are not interrupted.
*/
SEGMENT(rt_stay)                                        /* f returned: we go on */
{
    POP_FRAME(0);
    NEXT_STEP(rt_stay_here, 1, STEP_WRITE, vm.thread, 1, FALSE);
    if (EXPLORING && THREAD_RESUME(vm.thread) == FALSE) FAILED("a thread runs on two processors");
    THREAD_RESUME(vm.thread) = FALSE;
    NEXT_STEP(rt_stay_let_go, 1, STEP_LET_GO, vm.thread, 0, FALSE);
    LET_GO(ON_THE_WAY);
    RETURN(a1);
}

/* Save the stack in the current thread. */
#define SAVE_THREAD()                                                       \
    do {                                                                    \
        vm.sp = sp;                                                         \
        word k_ = capture(&vm), resume_ = k_;                               \
        NEXT_OPEN_END();                                                    \
        sp = vm.sp;                                                         \
        if (CURRENT_LEVEL) {                                                \
            vm.host->thread = vm.thread;                                    \
            OBJECT(resume_, KIND_VECTOR, 2);                                \
            INIT(resume_, 0, k_);                                           \
            INIT(resume_, 1, ADDRESS(vm.host));                             \
        }                                                                   \
        STORE(THREAD_RESUME(vm.thread), resume_);                           \
    } while (0)

SEGMENT(rt_suspend)
{
    POLL(rt_suspend, 1);
    STEP(rt_suspend, 1, STEP_SUSPEND, vm.thread, 1, FALSE);
    if (EXPLORING && vm.leaving) FAILED("a thread waits while it holds interruptions back");
    SAVE_THREAD();
    vm.leaving = ON_THE_WAY;
    FRAME(0, rt_stay);
    JUMP1(ENTRY_OF(a1, 1), a1, vm.thread);
}

/* (%ready! thread) */
SEGMENT(rt_readyX)
{
    start_scheduler();
    if (push(&vm, a1)) {                                /* to a processor that may be idle */
        pthread_mutex_lock(&idle_lock);
        pthread_cond_broadcast(&work);
        wake_watchman();
        pthread_mutex_unlock(&idle_lock);
    } else
        wake_somebody();
    RETURN(VOID);
}

/* (%yield) */
SEGMENT(rt_yield)
{
    if (!queues) RETURN(VOID);
    POLL(rt_yield, 0);
    STEP(rt_yield, 0, STEP_SUSPEND, vm.thread, 1, FALSE);
    SAVE_THREAD();
    push(&vm, vm.thread);
    FORWARD(rt_schedule);
}

/* (%sleep-until thread nanoseconds): puts a suspended thread to sleep. */
SEGMENT(rt_sleep_until)
{
    STEP(rt_sleep_until, 2, STEP_SLEEP, a1, UNFIX(a2), FALSE);
    start_scheduler();
    pthread_mutex_lock(&idle_lock);
    sleep_until(UNFIX(a2), a1, -1);
    pthread_mutex_unlock(&idle_lock);
    RETURN(VOID);
}

/* (%cancel-sleep thread): if it is still asleep, it will not wake up. Was it? */
SEGMENT(rt_cancel_sleep)
{
    STEP(rt_cancel_sleep, 1, STEP_CANCEL_SLEEP, a1, 0, FALSE);
    pthread_mutex_lock(&idle_lock);
    int asleep = cancel_sleep(a1);
    pthread_mutex_unlock(&idle_lock);
    RETURN(BOOL(asleep));
}

/* (%core-count) */
SEGMENT(rt_core_count) { RETURN(FIX(cores())); }

#ifdef EXPLORE                                          /* for lib/explore.scm */

/* (%run-ready thread): a processor of its own for a thread that is ready; drops the stack. */
SEGMENT(rt_run_ready)
{
    sp = vm.high;
    vm.thread = FALSE, vm.leaving = 0;
    FORWARD(rt_run);
}

/* (%made-ready): one of the threads made ready since the last call, or #f. */
SEGMENT(rt_made_ready)
{
    word thread = take_overflow(&vm, 0);
    RETURN(thread ? thread : FALSE);
}

/* (%wake thread): if it is asleep, no longer. Was it? */
SEGMENT(rt_wake)
{
    RETURN(BOOL(cancel_sleep(a1)));
}
#endif

